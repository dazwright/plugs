import Foundation

/// Configuration describing where Plugs should scan for audio plugins.
public struct ScanConfiguration: Codable, Equatable, Sendable {
    public var scanMainLibrary: Bool
    public var scanUserLibrary: Bool
    public var scanApplicationsForStandalones: Bool
    public var externalDrivePath: String?
    public var externalDriveName: String?
    public var includeAAXAndCLAP: Bool
    public var customAdditionalPaths: [String]

    public init(
        scanMainLibrary: Bool = true,
        scanUserLibrary: Bool = true,
        scanApplicationsForStandalones: Bool = true,
        externalDrivePath: String? = nil,
        externalDriveName: String? = nil,
        includeAAXAndCLAP: Bool = true,
        customAdditionalPaths: [String] = []
    ) {
        self.scanMainLibrary = scanMainLibrary
        self.scanUserLibrary = scanUserLibrary
        self.scanApplicationsForStandalones = scanApplicationsForStandalones
        self.externalDrivePath = externalDrivePath
        self.externalDriveName = externalDriveName
        self.includeAAXAndCLAP = includeAAXAndCLAP
        self.customAdditionalPaths = customAdditionalPaths
    }
}

/// Progress update emitted during scanning.
public struct ScanProgress: Sendable {
    public let stage: String
    public let foundFiles: Int
}

/// Scans the Main Library, User Profile Library, Applications (standalone plugins), and one configured External Drive.
public actor PluginScanner {
    private let registry: ManufacturerRegistry
    private let classifier: FunctionClassifier

    /// Known manager/hub apps and non-plugin utilities that shouldn't be treated as standalone instruments/effects.
    private static let excludedStandaloneKeywords: [String] = [
        "native access", "waves central", "arturia software center", "product portal",
        "ilok license manager", "pa installation manager", "ua connect", "softube central",
        "spitfire audio", "ik product manager", "xln online installer", "steinberg download assistant",
        "steinberg activation manager", "steinberg library manager", "roland cloud manager",
        "kilohearts installer", "toontrack product manager", "slate digital connect",
        "mpluginmanager", "aquarius", "splice", "uninstaller", "uninstall", "updater", "installer",
        "license manager", "download manager", "service center", "presonus hub", "output hub"
    ]

    /// Directories skipped during external drive recursive traversal to stay fast.
    private static let skippedDirectoryNames: Set<String> = [
        ".Spotlight-V100", ".Trashes", ".fseventsd", ".TemporaryItems", ".DocumentRevisions-V100",
        "Backups.backupdb", "node_modules", ".git", "Samples", "Sample Libraries", "Audio Files",
        "Kontakt Libraries", "NI Content"
    ]

    public init(registry: ManufacturerRegistry = .shared, classifier: FunctionClassifier = .shared) {
        self.registry = registry
        self.classifier = classifier
    }

    public func scan(
        configuration: ScanConfiguration,
        manualOverrides: [String: PluginFunctionType] = [:],
        aiCache: [String: CachedClassification] = [:],
        onProgress: (@Sendable (ScanProgress) -> Void)? = nil
    ) async -> [AudioPlugin] {
        var rawRecords: [RawPluginRecord] = []
        let homePath = FileManager.default.homeDirectoryForCurrentUser.path

        // 1. Main Library (/Library/Audio/Plug-Ins/...)
        if configuration.scanMainLibrary {
            onProgress?(ScanProgress(stage: "Scanning Main Library (/Library/Audio/Plug-Ins)…", foundFiles: rawRecords.count))
            let mainFormats = activePluginFormats(includeAAXAndCLAP: configuration.includeAAXAndCLAP)
            for format in mainFormats {
                guard let subpath = format.standardLibrarySubpath else { continue }
                let root = URL(fileURLWithPath: "/Library/\(subpath)")
                rawRecords.append(contentsOf: scanPluginDirectory(root: root, expectedFormats: [format], scope: .mainLibrary, maxDepth: 4))
            }
        }

        // 2. User Profile Library (~/Library/Audio/Plug-Ins/...)
        if configuration.scanUserLibrary {
            onProgress?(ScanProgress(stage: "Scanning User Library (~/Library/Audio/Plug-Ins)…", foundFiles: rawRecords.count))
            let userFormats = activePluginFormats(includeAAXAndCLAP: configuration.includeAAXAndCLAP)
            for format in userFormats {
                guard let subpath = format.standardLibrarySubpath else { continue }
                let root = URL(fileURLWithPath: "\(homePath)/Library/\(subpath)")
                rawRecords.append(contentsOf: scanPluginDirectory(root: root, expectedFormats: [format], scope: .userLibrary, maxDepth: 4))
            }
        }

        // 3. External Drive (if configured and mounted)
        if let externalPath = configuration.externalDrivePath,
           !externalPath.isEmpty,
           VolumeManager.isPathAccessible(externalPath) {
            let volumeName = configuration.externalDriveName ?? URL(fileURLWithPath: externalPath).lastPathComponent
            onProgress?(ScanProgress(stage: "Scanning External Drive (\(volumeName))…", foundFiles: rawRecords.count))

            let allowedFormats = Set(activePluginFormats(includeAAXAndCLAP: configuration.includeAAXAndCLAP) + [.standalone])
            let externalURL = URL(fileURLWithPath: externalPath)
            let externalScope = LibraryScope.externalDrive(volumeName: volumeName)

            let externalFound = scanExternalDrive(root: externalURL, allowedFormats: allowedFormats, scope: externalScope)
            rawRecords.append(contentsOf: externalFound)
        }

        // 4. Custom Additional Paths
        for customPath in configuration.customAdditionalPaths where VolumeManager.isPathAccessible(customPath) {
            let url = URL(fileURLWithPath: customPath)
            let allowedFormats = Set(activePluginFormats(includeAAXAndCLAP: configuration.includeAAXAndCLAP))
            let scope: LibraryScope = customPath.hasPrefix("/Volumes/")
                ? .externalDrive(volumeName: url.pathComponents.dropFirst(2).first ?? "External")
                : (customPath.hasPrefix(homePath) ? .userLibrary : .mainLibrary)
            rawRecords.append(contentsOf: scanPluginDirectory(root: url, expectedFormats: allowedFormats, scope: scope, maxDepth: 4))
        }

        // Build lookup index of known plugin names discovered so far to accurately pair standalone apps
        let discoveredNormalizedNames = Set(rawRecords.map { normalizeKey($0.metadata.displayName) })

        // 5. Standalone Audio Apps (/Applications & ~/Applications)
        if configuration.scanApplicationsForStandalones {
            onProgress?(ScanProgress(stage: "Scanning Standalone Audio Apps…", foundFiles: rawRecords.count))
            let appDirs: [(URL, LibraryScope)] = [
                (URL(fileURLWithPath: "/Applications"), .applications),
                (URL(fileURLWithPath: "\(homePath)/Applications"), .userApplications)
            ]

            for (dir, scope) in appDirs {
                let standalones = scanStandaloneApps(
                    root: dir,
                    scope: scope,
                    knownPluginNames: discoveredNormalizedNames
                )
                rawRecords.append(contentsOf: standalones)
            }
        }

        // Filter out standalone apps found on external drives that aren't actually audio plugins
        let filteredRecords = rawRecords.filter { record in
            guard record.format == .standalone else { return true }
            return isAudioStandaloneApp(metadata: record.metadata, url: record.url, knownPluginNames: discoveredNormalizedNames)
        }

        onProgress?(ScanProgress(stage: "Grouping formats and classifying plugins…", foundFiles: filteredRecords.count))

        // 6. Group installations belonging to the same plugin
        return groupAndEnrich(
            records: filteredRecords,
            manualOverrides: manualOverrides,
            aiCache: aiCache
        )
    }

    // MARK: - Directory Scanners

    private func activePluginFormats(includeAAXAndCLAP: Bool) -> [PluginFormat] {
        if includeAAXAndCLAP {
            return [.au, .vst3, .vst, .clap, .aax]
        }
        return [.au, .vst3, .vst]
    }

    private func scanPluginDirectory(
        root: URL,
        expectedFormats: Set<PluginFormat>,
        scope: LibraryScope,
        maxDepth: Int
    ) -> [RawPluginRecord] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else { return [] }

        var records: [RawPluginRecord] = []
        let rootDepth = root.pathComponents.count

        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return []
        }

        for case let fileURL as URL in enumerator {
            let depth = fileURL.pathComponents.count - rootDepth
            let ext = fileURL.pathExtension.lowercased()

            if let format = PluginFormat.from(fileExtension: ext) {
                // Never recurse inside a plugin or app bundle
                enumerator.skipDescendants()
                if expectedFormats.contains(format) {
                    let metadata = PluginMetadataReader.read(bundleURL: fileURL, format: format)
                    records.append(RawPluginRecord(url: fileURL, format: format, scope: scope, metadata: metadata))
                }
                continue
            }

            if depth >= maxDepth {
                enumerator.skipDescendants()
            }
        }

        return records
    }

    private func scanExternalDrive(
        root: URL,
        allowedFormats: Set<PluginFormat>,
        scope: LibraryScope
    ) -> [RawPluginRecord] {
        let fm = FileManager.default
        var records: [RawPluginRecord] = []
        var visitedPaths = Set<String>()

        // Fast-path standard audio plugin directories on the external volume
        let prioritySubpaths = [
            "Library/Audio/Plug-Ins/Components",
            "Library/Audio/Plug-Ins/VST3",
            "Library/Audio/Plug-Ins/VST",
            "Library/Audio/Plug-Ins/CLAP",
            "Audio/Plug-Ins/Components",
            "Audio/Plug-Ins/VST3",
            "Audio/Plug-Ins/VST",
            "Audio/Plug-Ins",
            "Plug-Ins",
            "Plugins",
            "VST",
            "VST3",
            "AU",
            "Components",
            "Applications"
        ]

        for subpath in prioritySubpaths {
            let candidate = root.appendingPathComponent(subpath)
            if fm.fileExists(atPath: candidate.path) {
                let found = scanPluginDirectory(root: candidate, expectedFormats: allowedFormats, scope: scope, maxDepth: 4)
                for item in found where visitedPaths.insert(item.url.path).inserted {
                    records.append(item)
                }
            }
        }

        // General bounded walk across top-level folders of the external drive (depth <= 4)
        let rootDepth = root.pathComponents.count
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return records
        }

        for case let fileURL as URL in enumerator {
            let name = fileURL.lastPathComponent
            if Self.skippedDirectoryNames.contains(name) {
                enumerator.skipDescendants()
                continue
            }

            let ext = fileURL.pathExtension.lowercased()
            if let format = PluginFormat.from(fileExtension: ext) {
                enumerator.skipDescendants()
                if allowedFormats.contains(format), visitedPaths.insert(fileURL.path).inserted {
                    let metadata = PluginMetadataReader.read(bundleURL: fileURL, format: format)
                    records.append(RawPluginRecord(url: fileURL, format: format, scope: scope, metadata: metadata))
                }
                continue
            }

            let depth = fileURL.pathComponents.count - rootDepth
            if depth >= 4 {
                enumerator.skipDescendants()
            }
        }

        return records
    }

    private func scanStandaloneApps(
        root: URL,
        scope: LibraryScope,
        knownPluginNames: Set<String>
    ) -> [RawPluginRecord] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else { return [] }

        var results: [RawPluginRecord] = []
        let rootDepth = root.pathComponents.count

        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return []
        }

        for case let fileURL as URL in enumerator {
            let depth = fileURL.pathComponents.count - rootDepth
            if fileURL.pathExtension.lowercased() == "app" {
                enumerator.skipDescendants()
                let metadata = PluginMetadataReader.read(bundleURL: fileURL, format: .standalone)
                if isAudioStandaloneApp(metadata: metadata, url: fileURL, knownPluginNames: knownPluginNames) {
                    results.append(RawPluginRecord(url: fileURL, format: .standalone, scope: scope, metadata: metadata))
                }
                continue
            }

            if depth >= 3 {
                enumerator.skipDescendants()
            }
        }

        return results
    }

    private func isAudioStandaloneApp(
        metadata: ExtractedBundleMetadata,
        url: URL,
        knownPluginNames: Set<String>
    ) -> Bool {
        let lowerName = metadata.displayName.lowercased()
        let lowerFile = url.deletingPathExtension().lastPathComponent.lowercased()

        // Never classify Plugs itself or Hub/Updater utilities as a standalone audio plugin
        if metadata.bundleIdentifier == "com.plugs.AudioPluginManager" { return false }
        for excluded in Self.excludedStandaloneKeywords {
            if lowerName.contains(excluded) || lowerFile.contains(excluded) {
                return false
            }
        }

        // 1. Matches a discovered VST/VST3/AU plugin by normalized name
        let normalized = normalizeKey(metadata.displayName)
        if knownPluginNames.contains(normalized) {
            return true
        }

        // 2. Matches a known audio plugin manufacturer (by bundle ID, copyright, or vendor folder)
        if registry.resolveManufacturer(
            hint: metadata.manufacturerHint,
            bundleIdentifier: metadata.bundleIdentifier,
            pluginName: metadata.displayName
        ) != nil {
            return true
        }

        // 3. Explicitly categorized as a Music app with AudioComponents embedded
        if metadata.rawAudioUnitType != nil {
            return true
        }

        return false
    }

    // MARK: - Grouping & Enrichment

    private func groupAndEnrich(
        records: [RawPluginRecord],
        manualOverrides: [String: PluginFunctionType],
        aiCache: [String: CachedClassification]
    ) -> [AudioPlugin] {
        var groups: [String: [RawPluginRecord]] = [:]

        for record in records {
            let resolvedVendor = registry.resolveManufacturer(
                hint: record.metadata.manufacturerHint,
                bundleIdentifier: record.metadata.bundleIdentifier,
                pluginName: record.metadata.displayName
            )
            let vendorName = resolvedVendor?.canonicalName ?? cleanManufacturerFallback(record.metadata.manufacturerHint)
            let groupKey = makeGroupKey(name: record.metadata.displayName, manufacturer: vendorName)
            groups[groupKey, default: []].append(record)
        }

        var plugins: [AudioPlugin] = []

        for (groupKey, groupRecords) in groups {
            // Prefer AU/VST3 record for best display name and vendor resolution
            let sortedRecords = groupRecords.sorted { $0.format < $1.format }
            let primary = sortedRecords.first!

            var resolvedInfo: ManufacturerInfo?
            for rec in sortedRecords {
                if let match = registry.resolveManufacturer(
                    hint: rec.metadata.manufacturerHint,
                    bundleIdentifier: rec.metadata.bundleIdentifier,
                    pluginName: rec.metadata.displayName
                ) {
                    resolvedInfo = match
                    break
                }
            }

            let manufacturerName = resolvedInfo?.canonicalName
                ?? sortedRecords.compactMap(\.metadata.manufacturerHint).first.map(cleanManufacturerFallback)
                ?? "Unknown Manufacturer"

            let installations = sortedRecords.map { rec in
                PluginInstallation(
                    format: rec.format,
                    path: rec.url.path,
                    fileName: rec.url.lastPathComponent,
                    scope: rec.scope,
                    bundleIdentifier: rec.metadata.bundleIdentifier,
                    version: rec.metadata.version,
                    buildVersion: rec.metadata.buildVersion,
                    installedDate: rec.metadata.installedDate,
                    lastUpdatedDate: rec.metadata.lastUpdatedDate,
                    sizeBytes: rec.metadata.sizeBytes,
                    architecture: rec.metadata.architecture,
                    sparkleFeedURL: rec.metadata.sparkleFeedURL,
                    rawAudioUnitType: rec.metadata.rawAudioUnitType,
                    rawVST3Subcategories: rec.metadata.rawVST3Subcategories,
                    rawDescription: rec.metadata.rawDescription
                )
            }

            // Classification priority: Manual override -> Cached AI/Online -> Local metadata + rules
            let functionType: PluginFunctionType
            let source: ClassificationSource
            let summary: String?

            if let manual = manualOverrides[groupKey] {
                functionType = manual
                source = .manual
                summary = aiCache[groupKey]?.summary
            } else if let cached = aiCache[groupKey] {
                functionType = cached.functionType
                source = cached.source
                summary = cached.summary
            } else {
                let local = classifier.classifyLocally(
                    name: primary.metadata.displayName,
                    manufacturer: manufacturerName,
                    installations: installations
                )
                functionType = local.functionType
                source = local.source
                summary = local.summary
            }

            // Initial update status based on Hub App or Sparkle/Website availability
            let initialUpdateStatus = initialStatus(for: resolvedInfo, hasSparkleFeed: installations.contains { $0.sparkleFeedURL != nil })

            plugins.append(
                AudioPlugin(
                    id: groupKey,
                    name: primary.metadata.displayName,
                    manufacturer: manufacturerName,
                    functionType: functionType,
                    classificationSource: source,
                    summary: summary,
                    installations: installations,
                    updateStatus: initialUpdateStatus,
                    manufacturerInfo: resolvedInfo
                )
            )
        }

        return plugins.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func initialStatus(for manufacturer: ManufacturerInfo?, hasSparkleFeed: Bool) -> UpdateStatus {
        if hasSparkleFeed {
            return .unchecked
        }
        if let hub = manufacturer?.hubApp {
            let installedPath = registry.installedHubAppPath(for: hub)
            return .managedByHub(
                hubName: hub.name,
                isInstalled: installedPath != nil,
                appPath: installedPath,
                fallbackURL: manufacturer?.updatesURL ?? hub.downloadURL
            )
        }
        if let manufacturer {
            if !manufacturer.githubRepoMap.isEmpty {
                return .unchecked
            }
            return .manualCheck(websiteURL: manufacturer.updatesURL)
        }
        return .unchecked
    }

    private func makeGroupKey(name: String, manufacturer: String) -> String {
        let normName = normalizeKey(name)
        let normVendor = normalizeKey(manufacturer)
        if normVendor.isEmpty || normVendor == "unknownmanufacturer" {
            return normName
        }
        // Avoid duplicating vendor prefix when plugin name already starts with manufacturer name (e.g. "BLEASS Delay")
        if normName.hasPrefix(normVendor) {
            return normName
        }
        return "\(normVendor)::\(normName)"
    }

    private func normalizeKey(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: #"[^a-z0-9]"#, with: "", options: .regularExpression)
    }

    private func cleanManufacturerFallback(_ raw: String?) -> String {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Unknown Manufacturer"
        }
        let cleaned = raw
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Title-case all-lowercase reverse-DNS vendor tokens (e.g. "fabfilter" -> "Fabfilter")
        if cleaned == cleaned.lowercased() {
            return cleaned.capitalized
        }
        return cleaned
    }
}

private struct RawPluginRecord: Sendable {
    let url: URL
    let format: PluginFormat
    let scope: LibraryScope
    let metadata: ExtractedBundleMetadata
}
