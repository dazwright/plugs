import AppKit
import Foundation

/// Discovers all plugin bundles (VST, VST3, AU, Standalone, CLAP, AAX) and related
/// support files (Preferences, Application Support, Presets, Caches), then safely
/// moves user-selected items to macOS Trash (elevating once with admin privileges
/// only for root-owned `/Library` or `/Applications` items).
public actor PluginUninstaller {
    public static let shared = PluginUninstaller()

    public init() {}

    /// Builds a preview checklist of everything associated with `plugin`.
    public func buildPlan(for plugin: AudioPlugin) -> UninstallPlan {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var items: [UninstallItem] = []
        var seenPaths = Set<String>()

        func addItem(
            path: String,
            kind: UninstallItemKind,
            format: PluginFormat? = nil,
            isSelected: Bool = true,
            note: String? = nil
        ) {
            let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
            guard fm.fileExists(atPath: standardized),
                  seenPaths.insert(standardized).inserted
            else { return }

            let url = URL(fileURLWithPath: standardized)
            let size = PluginMetadataReader.directorySize(at: url, fileManager: fm)
            let requiresAdmin = !fm.isDeletableFile(atPath: standardized)
                || standardized.hasPrefix("/Library/")
                || standardized.hasPrefix("/Applications/")

            items.append(
                UninstallItem(
                    path: standardized,
                    displayName: url.lastPathComponent,
                    kind: kind,
                    format: format,
                    sizeBytes: size,
                    requiresAdmin: requiresAdmin,
                    isSelected: isSelected,
                    note: note
                )
            )
        }

        // 1. All installed plugin & standalone bundles
        for install in plugin.installations {
            let kind: UninstallItemKind = install.format == .standalone ? .standaloneApp : .pluginBundle
            addItem(
                path: install.path,
                kind: kind,
                format: install.format,
                isSelected: true,
                note: "\(install.format.displayName) in \(install.scope.displayName)"
            )
        }

        // 2. Bundle-ID matched Preferences, Caches, Saved State
        for bundleID in plugin.bundleIdentifiers where bundleID.count >= 5 {
            addItem(
                path: "\(home)/Library/Preferences/\(bundleID).plist",
                kind: .preferences,
                isSelected: true,
                note: "User preference file"
            )
            addItem(
                path: "/Library/Preferences/\(bundleID).plist",
                kind: .preferences,
                isSelected: true,
                note: "System preference file"
            )
            addItem(
                path: "\(home)/Library/Caches/\(bundleID)",
                kind: .caches,
                isSelected: true,
                note: "User cache folder"
            )
            addItem(
                path: "\(home)/Library/Saved Application State/\(bundleID).savedState",
                kind: .caches,
                isSelected: true,
                note: "Saved window state"
            )
            addItem(
                path: "\(home)/Library/HTTPStorages/\(bundleID)",
                kind: .caches,
                isSelected: true,
                note: "Cached network storage"
            )
        }

        // 3. Plugin-specific Application Support & Presets (strictly scoped to plugin name, never whole vendor folder)
        let cleanName = plugin.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let vendorName = plugin.manufacturer.trimmingCharacters(in: .whitespacesAndNewlines)
        let nameCandidates = candidateFolderNames(pluginName: cleanName, vendorName: vendorName)

        if cleanName.count >= 3 {
            let vendorRoots = candidateVendorNames(plugin: plugin)

            for nameVariant in nameCandidates where nameVariant.count >= 3 {
                // Direct plugin folder inside Application Support
                addItem(
                    path: "\(home)/Library/Application Support/\(nameVariant)",
                    kind: .applicationSupport,
                    isSelected: true,
                    note: "User support files"
                )
                addItem(
                    path: "/Library/Application Support/\(nameVariant)",
                    kind: .applicationSupport,
                    isSelected: true,
                    note: "Shared support files"
                )

                // Vendor-nested plugin folder: <Library>/Application Support/<Vendor>/<Plugin>
                for vendor in vendorRoots {
                    addItem(
                        path: "\(home)/Library/Application Support/\(vendor)/\(nameVariant)",
                        kind: .applicationSupport,
                        isSelected: true,
                        note: "User support files under \(vendor)"
                    )
                    addItem(
                        path: "/Library/Application Support/\(vendor)/\(nameVariant)",
                        kind: .applicationSupport,
                        isSelected: true,
                        note: "Shared support files under \(vendor)"
                    )

                    // Presets (unchecked by default so custom presets aren't lost unintentionally)
                    addItem(
                        path: "\(home)/Library/Audio/Presets/\(vendor)/\(nameVariant)",
                        kind: .presets,
                        isSelected: false,
                        note: "User presets — unchecked by default to protect custom patches"
                    )
                    addItem(
                        path: "/Library/Audio/Presets/\(vendor)/\(nameVariant)",
                        kind: .presets,
                        isSelected: false,
                        note: "Shared presets — unchecked by default"
                    )
                }
            }
        }

        return UninstallPlan(plugin: plugin, items: items)
    }

    /// Executes removal by moving selected items to macOS Trash.
    /// Elevates via macOS admin dialog once if any selected files require root permissions.
    public func execute(plan: UninstallPlan) async -> UninstallResult {
        let fm = FileManager.default
        let selected = plan.selectedItems
        var removed: [String] = []
        var needsAdmin: [UninstallItem] = []
        var failed: [(path: String, reason: String)] = []

        // Pass 1: Trash directly via FileManager (works without elevation for user library & external drives)
        for item in selected {
            guard fm.fileExists(atPath: item.path) else {
                removed.append(item.path)
                continue
            }

            do {
                try fm.trashItem(at: item.url, resultingItemURL: nil)
                removed.append(item.path)
            } catch {
                needsAdmin.append(item)
            }
        }

        // Pass 2: Move remaining root-owned items to the user's ~/.Trash in a single admin prompt
        if !needsAdmin.isEmpty {
            let adminOutcome = await trashWithAdminPrivileges(items: needsAdmin)
            removed.append(contentsOf: adminOutcome.removed)
            failed.append(contentsOf: adminOutcome.failed)
        }

        return UninstallResult(removedPaths: removed, failedItems: failed)
    }

    // MARK: - Privileged Trash Move

    @MainActor
    private func trashWithAdminPrivileges(items: [UninstallItem]) -> (removed: [String], failed: [(String, String)]) {
        let fm = FileManager.default
        let trashDir = fm.homeDirectoryForCurrentUser.appendingPathComponent(".Trash").path
        let timestamp = Int(Date().timeIntervalSince1970)

        var shellCommands: [String] = []
        for item in items {
            let src = shellQuote(item.path)
            let baseName = URL(fileURLWithPath: item.path).lastPathComponent
            let destCandidate = "\(trashDir)/\(baseName)"
            let destPath = fm.fileExists(atPath: destCandidate)
                ? "\(trashDir)/\(baseName)_\(timestamp)"
                : destCandidate
            let dst = shellQuote(destPath)
            shellCommands.append("if [ -e \(src) ]; then mv \(src) \(dst); fi")
        }

        let joinedScript = shellCommands.joined(separator: " && ")
        let escapedForAppleScript = joinedScript
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let appleScriptSource = """
        do shell script "\(escapedForAppleScript)" with administrator privileges
        """

        var errorDict: NSDictionary?
        let script = NSAppleScript(source: appleScriptSource)
        _ = script?.executeAndReturnError(&errorDict)

        var removed: [String] = []
        var failed: [(String, String)] = []

        if let errorDict {
            let message = (errorDict[NSAppleScript.errorMessage] as? String) ?? "Administrator authentication failed or was cancelled."
            for item in items {
                if !fm.fileExists(atPath: item.path) {
                    removed.append(item.path)
                } else {
                    failed.append((item.path, message))
                }
            }
        } else {
            for item in items {
                if !fm.fileExists(atPath: item.path) {
                    removed.append(item.path)
                } else {
                    failed.append((item.path, "File still exists after removal attempt."))
                }
            }
        }

        return (removed, failed)
    }

    // MARK: - Name Normalization Helpers

    private func candidateFolderNames(pluginName: String, vendorName: String) -> [String] {
        var names = [pluginName]
        // Also try name without leading vendor prefix (e.g. "BLEASS Delay" -> "Delay")
        if !vendorName.isEmpty && pluginName.lowercased().hasPrefix(vendorName.lowercased() + " ") {
            let stripped = String(pluginName.dropFirst(vendorName.count + 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            if stripped.count >= 3 {
                names.append(stripped)
            }
        }
        return Array(Set(names))
    }

    private func candidateVendorNames(plugin: AudioPlugin) -> [String] {
        var names: [String] = []
        if plugin.manufacturer != "Unknown Manufacturer" {
            names.append(plugin.manufacturer)
        }
        if let canonical = plugin.manufacturerInfo?.canonicalName {
            names.append(canonical)
        }
        return Array(Set(names))
    }

    nonisolated private func shellQuote(_ path: String) -> String {
        "'\(path.replacingOccurrences(of: "'", with: "'\\''"))'"
    }
}
