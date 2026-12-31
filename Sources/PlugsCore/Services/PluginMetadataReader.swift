import Foundation

/// Raw metadata extracted directly from a macOS plugin bundle (`.vst`, `.vst3`, `.component`, `.app`, `.clap`, `.aaxplugin`).
public struct ExtractedBundleMetadata: Sendable {
    public let displayName: String
    public let manufacturerHint: String?
    public let bundleIdentifier: String?
    public let version: String?
    public let buildVersion: String?
    public let installedDate: Date?
    public let lastUpdatedDate: Date?
    public let sizeBytes: Int64
    public let architecture: BinaryArchitecture
    public let sparkleFeedURL: String?
    public let rawAudioUnitType: String?
    public let rawVST3Subcategories: [String]
    public let rawDescription: String?
    public let appCategory: String?
    public let copyright: String?
}

/// Reads Info.plist, VST3 moduleinfo.json, AU AudioComponents, Mach-O headers, timestamps, and disk sizes.
public enum PluginMetadataReader {
    public static func read(bundleURL: URL, format: PluginFormat) -> ExtractedBundleMetadata {
        let fm = FileManager.default
        let fallbackName = bundleURL.deletingPathExtension().lastPathComponent

        let plistURL = bundleURL.appendingPathComponent("Contents/Info.plist")
        let plist = readPlistDictionary(at: plistURL)

        let bundleIdentifier = plist?["CFBundleIdentifier"] as? String
        let shortVersion = (plist?["CFBundleShortVersionString"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let buildVersion = (plist?["CFBundleVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let sparkleFeedURL = (plist?["SUFeedURL"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let appCategory = plist?["LSApplicationCategoryType"] as? String
        let copyright = (plist?["NSHumanReadableCopyright"] as? String) ?? (plist?["CFBundleGetInfoString"] as? String)

        var displayName = fallbackName
        var manufacturerHint: String?
        var rawAudioUnitType: String?
        var rawDescription: String?

        // 1. Audio Unit AudioComponents metadata (often the richest source on macOS)
        if let audioComponents = plist?["AudioComponents"] as? [[String: Any]], let first = audioComponents.first {
            if let auName = first["name"] as? String, !auName.isEmpty {
                // Standard AU format is "Manufacturer: Plugin Name"
                if let colonRange = auName.range(of: ":") {
                    let vendor = String(auName[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let pluginTitle = String(auName[colonRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !vendor.isEmpty { manufacturerHint = vendor }
                    if !pluginTitle.isEmpty { displayName = pluginTitle }
                } else {
                    displayName = auName
                }
            }
            if let auType = first["type"] as? String {
                rawAudioUnitType = auType
            }
            if let desc = first["description"] as? String, !desc.isEmpty {
                rawDescription = desc
            }
        }

        // 2. VST3 moduleinfo.json (VST3 SDK 3.7+ standard)
        var rawVST3Subcategories: [String] = []
        var vst3Version: String?
        if format == .vst3, let moduleInfo = readVST3ModuleInfo(bundleURL: bundleURL) {
            if let vendor = moduleInfo.vendor, !vendor.isEmpty, manufacturerHint == nil {
                manufacturerHint = vendor
            }
            if let name = moduleInfo.pluginName, !name.isEmpty, displayName == fallbackName {
                displayName = name
            }
            rawVST3Subcategories = moduleInfo.subcategories
            vst3Version = moduleInfo.version
        }

        // 3. Fallback display name from Info.plist
        if displayName == fallbackName {
            if let plistDisplay = plist?["CFBundleDisplayName"] as? String, !plistDisplay.isEmpty {
                displayName = plistDisplay
            } else if let plistName = plist?["CFBundleName"] as? String, !plistName.isEmpty {
                displayName = plistName
            }
        }

        // 4. Fallback manufacturer hint from copyright / bundle ID / parent folder
        if manufacturerHint == nil {
            manufacturerHint = extractManufacturerHint(
                copyright: copyright,
                bundleIdentifier: bundleIdentifier,
                bundleURL: bundleURL
            )
        }

        // 5. Executable binary path for Mach-O architecture and accurate modification date
        let executableName = (plist?["CFBundleExecutable"] as? String) ?? fallbackName
        let executableURL = bundleURL.appendingPathComponent("Contents/MacOS/\(executableName)")
        let architecture = detectArchitecture(executableURL: executableURL)

        // 6. Dates: installed (creation/added) and last updated (executable or bundle modification)
        let resourceKeys: Set<URLResourceKey> = [
            .creationDateKey,
            .addedToDirectoryDateKey,
            .contentModificationDateKey
        ]
        let bundleValues = try? bundleURL.resourceValues(forKeys: resourceKeys)
        let execValues = try? executableURL.resourceValues(forKeys: [.contentModificationDateKey])

        let candidateInstallDates = [bundleValues?.creationDate, bundleValues?.addedToDirectoryDate].compactMap { $0 }
        let installedDate = candidateInstallDates.min()
        let lastUpdatedDate = execValues?.contentModificationDate ?? bundleValues?.contentModificationDate

        // 7. Bundle size on disk
        let sizeBytes = directorySize(at: bundleURL, fileManager: fm)

        let resolvedVersion = (shortVersion?.isEmpty == false ? shortVersion : nil) ?? vst3Version

        return ExtractedBundleMetadata(
            displayName: cleanPluginName(displayName),
            manufacturerHint: manufacturerHint,
            bundleIdentifier: bundleIdentifier,
            version: resolvedVersion,
            buildVersion: buildVersion,
            installedDate: installedDate,
            lastUpdatedDate: lastUpdatedDate,
            sizeBytes: sizeBytes,
            architecture: architecture,
            sparkleFeedURL: sparkleFeedURL,
            rawAudioUnitType: rawAudioUnitType,
            rawVST3Subcategories: rawVST3Subcategories,
            rawDescription: rawDescription,
            appCategory: appCategory,
            copyright: copyright
        )
    }

    // MARK: - Helpers

    private static func readPlistDictionary(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    private struct VST3ModuleInfo {
        let vendor: String?
        let pluginName: String?
        let version: String?
        let subcategories: [String]
    }

    private static func readVST3ModuleInfo(bundleURL: URL) -> VST3ModuleInfo? {
        let candidates = [
            bundleURL.appendingPathComponent("Contents/Resources/moduleinfo.json"),
            bundleURL.appendingPathComponent("Contents/moduleinfo.json")
        ]

        guard let url = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let factoryInfo = json["Factory Info"] as? [String: Any]
        let vendor = factoryInfo?["Vendor"] as? String

        var pluginName: String?
        var version: String?
        var subcategories: [String] = []

        if let classes = json["Classes"] as? [[String: Any]] {
            // Prefer the main "Audio Module Class"
            let audioClass = classes.first(where: {
                ($0["Category"] as? String)?.localizedCaseInsensitiveContains("Audio Module") == true
            }) ?? classes.first

            if let audioClass {
                pluginName = audioClass["Name"] as? String
                version = audioClass["Version"] as? String
                if let subs = audioClass["Sub Categories"] as? [String] {
                    subcategories = subs
                } else if let subString = audioClass["Sub Categories"] as? String {
                    subcategories = subString.components(separatedBy: "|")
                }
            }
        }

        return VST3ModuleInfo(
            vendor: vendor,
            pluginName: pluginName,
            version: version,
            subcategories: subcategories
        )
    }

    /// Reads Mach-O magic and CPU type headers without spawning external processes.
    public static func detectArchitecture(executableURL: URL) -> BinaryArchitecture {
        guard let handle = try? FileHandle(forReadingFrom: executableURL) else {
            return .unknown
        }
        defer { try? handle.close() }

        guard let header = try? handle.read(upToCount: 64), header.count >= 12 else {
            return .unknown
        }

        let magicBE = header.readUInt32BigEndian(at: 0)
        let magicLE = header.readUInt32LittleEndian(at: 0)

        // Universal Fat Binary (FAT_MAGIC 0xCAFEBABE or FAT_MAGIC_64 0xCAFEBABF)
        if magicBE == 0xCAFEBABE || magicBE == 0xCAFEBABF {
            let nfatArch = Int(header.readUInt32BigEndian(at: 4))
            var hasArm64 = false
            var hasX86_64 = false
            let stride = magicBE == 0xCAFEBABF ? 32 : 20

            let totalNeeded = 8 + min(nfatArch, 8) * stride
            try? handle.seek(toOffset: 0)
            guard let fatData = try? handle.read(upToCount: totalNeeded) else {
                return .universal
            }

            for i in 0..<min(nfatArch, 8) {
                let offset = 8 + i * stride
                guard offset + 4 <= fatData.count else { break }
                let cpuType = fatData.readUInt32BigEndian(at: offset)
                if cpuType == 0x0100000C { hasArm64 = true }   // CPU_TYPE_ARM64
                if cpuType == 0x01000007 { hasX86_64 = true }  // CPU_TYPE_X86_64
            }

            if hasArm64 && hasX86_64 { return .universal }
            if hasArm64 { return .appleSilicon }
            if hasX86_64 { return .intel }
            return .universal
        }

        // Single-architecture 64-bit Mach-O (MH_MAGIC_64 = 0xFEEDFACF)
        if magicLE == 0xFEEDFACF {
            let cpuType = header.readUInt32LittleEndian(at: 4)
            if cpuType == 0x0100000C { return .appleSilicon }
            if cpuType == 0x01000007 { return .intel }
        }

        return .unknown
    }

    public static func directorySize(at url: URL, fileManager: FileManager = .default) -> Int64 {
        let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            let vals = try? url.resourceValues(forKeys: [.fileSizeKey])
            return Int64(vals?.fileSize ?? 0)
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true
            else { continue }
            total += Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }
        return total
    }

    private static func extractManufacturerHint(
        copyright: String?,
        bundleIdentifier: String?,
        bundleURL: URL
    ) -> String? {
        // Check reverse-DNS bundle identifier second segment (e.g. com.bleass.delay -> bleass)
        if let bundleID = bundleIdentifier {
            let parts = bundleID.split(separator: ".").map(String.init)
            if parts.count >= 2 {
                let candidate = parts[1]
                let generic = ["apple", "audio", "plugin", "vst", "vst3", "au", "yourcompany", "company", "mycompany"]
                if !generic.contains(candidate.lowercased()) {
                    return candidate
                }
            }
        }

        // Check parent folder if nested under e.g. /Library/Audio/Plug-Ins/VST3/FabFilter/...
        let parentName = bundleURL.deletingLastPathComponent().lastPathComponent
        let standardParents = Set(["Components", "VST", "VST3", "CLAP", "Plug-Ins", "Applications", "Audio"])
        if !standardParents.contains(parentName) && !parentName.isEmpty {
            return parentName
        }

        // Check copyright string
        if let copyright, !copyright.isEmpty {
            let cleaned = copyright
                .replacingOccurrences(of: #"(?i)copyright\s*"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"©"#, with: "")
                .replacingOccurrences(of: #"\b(19|20)\d{2}(-\d{2,4})?\b"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"(?i)all rights reserved\.?"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            if !cleaned.isEmpty && cleaned.count < 60 {
                return cleaned
            }
        }

        return nil
    }

    private static func cleanPluginName(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffixes = [" (AU)", " (VST3)", " (VST)", " AU", " VST3", " VST2", " VST", " Standalone"]
        for suffix in suffixes where name.hasSuffix(suffix) && name.count > suffix.count + 2 {
            name = String(name.dropLast(suffix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return name
    }
}

private extension Data {
    func readUInt32BigEndian(at offset: Int) -> UInt32 {
        let b0 = UInt32(self[offset]) << 24
        let b1 = UInt32(self[offset + 1]) << 16
        let b2 = UInt32(self[offset + 2]) << 8
        let b3 = UInt32(self[offset + 3])
        return b0 | b1 | b2 | b3
    }

    func readUInt32LittleEndian(at offset: Int) -> UInt32 {
        let b0 = UInt32(self[offset])
        let b1 = UInt32(self[offset + 1]) << 8
        let b2 = UInt32(self[offset + 2]) << 16
        let b3 = UInt32(self[offset + 3]) << 24
        return b0 | b1 | b2 | b3
    }
}
