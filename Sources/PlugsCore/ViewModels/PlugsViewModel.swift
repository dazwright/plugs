import AppKit
import Foundation
import SwiftUI

/// Sidebar filter selection.
public enum SidebarFilter: Hashable, Sendable {
    case all
    case updatesAvailable
    case mainLibrary
    case userLibrary
    case externalDrive
    case format(PluginFormat)
    case functionType(PluginFunctionType)
    case manufacturer(String)
}

/// Primary grouping / organization mode requested by the user.
public enum PluginGroupingMode: String, CaseIterable, Identifiable, Sendable {
    case none = "All Plugins"
    case fileType = "File Type (VST, VST3, AU)"
    case functionType = "Function Type"
    case manufacturer = "Manufacturer"

    public var id: String { rawValue }
}

/// Secondary sort order within groups or flat list.
public enum PluginSortOrder: String, CaseIterable, Identifiable, Sendable {
    case nameAsc = "Name (A–Z)"
    case manufacturerAsc = "Manufacturer"
    case functionAsc = "Function Type"
    case fileType = "File Type"
    case installedNewest = "Installed (Newest)"
    case updatedNewest = "Last Updated (Newest)"
    case updateStatus = "Update Status"
    case sizeDesc = "Size (Largest)"

    public var id: String { rawValue }
}

/// A display section in the plugin list when grouping is enabled.
public struct PluginSection: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let plugins: [AudioPlugin]
}

/// Display layout mode for the main plugin canvas.
public enum PluginViewMode: String, CaseIterable, Identifiable, Sendable {
    case grid
    case list

    public var id: String { rawValue }
}

/// Inline search scope selector (matches PlugHub-style scoped search).
public enum PluginSearchScope: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case name = "Name"
    case manufacturer = "Vendor"
    case functionType = "Function"
    case format = "Format"

    public var id: String { rawValue }
}

/// Central `@MainActor` view model powering Plugs.
@MainActor
public final class PlugsViewModel: ObservableObject {
    @Published public var plugins: [AudioPlugin] = []
    @Published public var selectedPluginID: String?
    @Published public var sidebarFilter: SidebarFilter = .all
    @Published public var groupingMode: PluginGroupingMode = .manufacturer
    @Published public var sortOrder: PluginSortOrder = .nameAsc
    @Published public var viewMode: PluginViewMode = .grid
    @Published public var searchScope: PluginSearchScope = .all
    @Published public var searchText: String = ""

    @Published public var isScanning: Bool = false
    @Published public var scanStage: String = ""
    @Published public var isCheckingUpdates: Bool = false
    @Published public var isRunningAIClassification: Bool = false
    @Published public var statusBanner: String?

    @Published public var settings: PlugsSettings
    @Published public var mountedVolumes: [ExternalVolume] = []

    @Published public var activeUninstallPlan: UninstallPlan?
    @Published public var isUninstalling: Bool = false
    @Published public var lastUninstallResult: UninstallResult?
    @Published public var showUninstallResultAlert: Bool = false

    private let store: PersistenceStore
    private let scanner: PluginScanner
    private let classifier: FunctionClassifier
    private let updateChecker: UpdateChecker
    private let uninstaller: PluginUninstaller
    private let registry: ManufacturerRegistry

    private var manualOverrides: [String: PluginFunctionType]
    private var classificationCache: [String: CachedClassification]

    public init(
        store: PersistenceStore = .shared,
        scanner: PluginScanner = PluginScanner(),
        classifier: FunctionClassifier = .shared,
        updateChecker: UpdateChecker = UpdateChecker(),
        uninstaller: PluginUninstaller = .shared,
        registry: ManufacturerRegistry = .shared
    ) {
        self.store = store
        self.scanner = scanner
        self.classifier = classifier
        self.updateChecker = updateChecker
        self.uninstaller = uninstaller
        self.registry = registry

        self.settings = store.loadSettings()
        self.manualOverrides = store.loadManualOverrides()
        self.classificationCache = store.loadClassificationCache()
        self.mountedVolumes = VolumeManager.mountedExternalVolumes()
    }

    // MARK: - Derived Collections

    public var selectedPlugin: AudioPlugin? {
        guard let selectedPluginID else { return nil }
        return plugins.first { $0.id == selectedPluginID }
    }

    public var allManufacturers: [String] {
        Array(Set(plugins.map(\.manufacturer)))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    public var presentFunctionTypes: [PluginFunctionType] {
        Array(Set(plugins.map(\.functionType))).sorted()
    }

    public var presentFormats: [PluginFormat] {
        Array(Set(plugins.flatMap(\.formats))).sorted()
    }

    public var updatesAvailableCount: Int {
        plugins.filter { $0.updateStatus.hasUpdateAvailable }.count
    }

    public var uncategorizedCount: Int {
        plugins.filter { $0.functionType == .uncategorized }.count
    }

    public var externalDriveConnected: Bool {
        guard let path = settings.scanConfig.externalDrivePath, !path.isEmpty else {
            return false
        }
        return VolumeManager.isPathAccessible(path)
    }

    public var currentViewTitle: String {
        switch sidebarFilter {
        case .all: return "All Plugins"
        case .updatesAvailable: return "Updates Available"
        case .mainLibrary: return "Main Library"
        case .userLibrary: return "User Library"
        case .externalDrive:
            return settings.scanConfig.externalDriveName ?? "External Drive"
        case .format(let format): return format.displayName
        case .functionType(let fn): return fn.rawValue
        case .manufacturer(let vendor): return vendor
        }
    }

    public var filteredPlugins: [AudioPlugin] {
        var result = plugins

        // 1. Sidebar filter
        switch sidebarFilter {
        case .all:
            break
        case .updatesAvailable:
            result = result.filter { $0.updateStatus.hasUpdateAvailable }
        case .mainLibrary:
            result = result.filter { plugin in
                plugin.installations.contains { $0.scope == .mainLibrary || $0.scope == .applications }
            }
        case .userLibrary:
            result = result.filter { plugin in
                plugin.installations.contains { $0.scope == .userLibrary || $0.scope == .userApplications }
            }
        case .externalDrive:
            result = result.filter(\.isOnExternalDrive)
        case .format(let format):
            result = result.filter { $0.formats.contains(format) }
        case .functionType(let fn):
            result = result.filter { $0.functionType == fn }
        case .manufacturer(let vendor):
            result = result.filter { $0.manufacturer == vendor }
        }

        // 2. Search query (respects selected search scope)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            result = result.filter { plugin in
                switch searchScope {
                case .all:
                    if plugin.name.lowercased().contains(query) { return true }
                    if plugin.manufacturer.lowercased().contains(query) { return true }
                    if plugin.functionType.rawValue.lowercased().contains(query) { return true }
                    if plugin.formats.contains(where: { $0.rawValue.lowercased().contains(query) }) { return true }
                    if plugin.bundleIdentifiers.contains(where: { $0.lowercased().contains(query) }) { return true }
                    if plugin.installations.contains(where: { $0.path.lowercased().contains(query) }) { return true }
                    return false
                case .name:
                    return plugin.name.lowercased().contains(query)
                case .manufacturer:
                    return plugin.manufacturer.lowercased().contains(query)
                case .functionType:
                    return plugin.functionType.rawValue.lowercased().contains(query)
                case .format:
                    return plugin.formats.contains(where: {
                        $0.rawValue.lowercased().contains(query) || $0.displayName.lowercased().contains(query)
                    })
                }
            }
        }

        // 3. Sort
        return sort(plugins: result, by: sortOrder)
    }

    public var groupedSections: [PluginSection] {
        let items = filteredPlugins

        switch groupingMode {
        case .none:
            return [PluginSection(id: "all", title: "Plugins (\(items.count))", systemImage: "square.grid.2x2", plugins: items)]

        case .fileType:
            var sections: [PluginSection] = []
            for format in PluginFormat.allCases {
                let matching = items.filter { $0.formats.contains(format) }
                if !matching.isEmpty {
                    sections.append(
                        PluginSection(
                            id: "fmt-\(format.rawValue)",
                            title: "\(format.displayName) (\(matching.count))",
                            systemImage: format.systemImage,
                            plugins: matching
                        )
                    )
                }
            }
            return sections

        case .functionType:
            let grouped = Dictionary(grouping: items, by: \.functionType)
            return grouped.keys.sorted().map { fn in
                let list = grouped[fn] ?? []
                return PluginSection(
                    id: "fn-\(fn.rawValue)",
                    title: "\(fn.rawValue) (\(list.count))",
                    systemImage: fn.systemImage,
                    plugins: list
                )
            }

        case .manufacturer:
            let grouped = Dictionary(grouping: items, by: \.manufacturer)
            return grouped.keys.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }.map { vendor in
                let list = grouped[vendor] ?? []
                return PluginSection(
                    id: "mfr-\(vendor)",
                    title: "\(vendor) (\(list.count))",
                    systemImage: "building.2",
                    plugins: list
                )
            }
        }
    }

    // MARK: - Counts for Sidebar Badges

    public func count(for filter: SidebarFilter) -> Int {
        switch filter {
        case .all:
            return plugins.count
        case .updatesAvailable:
            return updatesAvailableCount
        case .mainLibrary:
            return plugins.filter { $0.installations.contains { $0.scope == .mainLibrary || $0.scope == .applications } }.count
        case .userLibrary:
            return plugins.filter { $0.installations.contains { $0.scope == .userLibrary || $0.scope == .userApplications } }.count
        case .externalDrive:
            return plugins.filter(\.isOnExternalDrive).count
        case .format(let format):
            return plugins.filter { $0.formats.contains(format) }.count
        case .functionType(let fn):
            return plugins.filter { $0.functionType == fn }.count
        case .manufacturer(let vendor):
            return plugins.filter { $0.manufacturer == vendor }.count
        }
    }

    // MARK: - Scanning

    public func refreshMountedVolumes() {
        mountedVolumes = VolumeManager.mountedExternalVolumes()
    }

    public func scanAll() async {
        guard !isScanning else { return }
        isScanning = true
        scanStage = "Starting scan…"
        statusBanner = nil
        refreshMountedVolumes()

        let config = settings.scanConfig
        let overrides = manualOverrides
        let cache = classificationCache

        let scanned = await scanner.scan(
            configuration: config,
            manualOverrides: overrides,
            aiCache: cache
        ) { [weak self] progress in
            Task { @MainActor in
                self?.scanStage = "\(progress.stage) (\(progress.foundFiles) files)"
            }
        }

        plugins = scanned
        if let currentID = selectedPluginID, !plugins.contains(where: { $0.id == currentID }) {
            selectedPluginID = plugins.first?.id
        } else if selectedPluginID == nil {
            selectedPluginID = plugins.first?.id
        }

        isScanning = false
        scanStage = ""
        statusBanner = "Found \(plugins.count) plugins across \(plugins.reduce(0) { $0 + $1.installations.count }) files."

        // Automatically run online/AI classification for uncategorized plugins if enabled
        if settings.autoOnlineLookupForUncategorized && uncategorizedCount > 0 {
            await classifyUncategorizedOnlineOrAI()
        }
    }

    // MARK: - External Drive Selection

    public func selectExternalDrive(_ volume: ExternalVolume?) {
        settings.scanConfig.externalDrivePath = volume?.path
        settings.scanConfig.externalDriveName = volume?.name
        saveSettings()
        Task { await scanAll() }
    }

    public func chooseExternalDriveFolderViaPanel() {
        let panel = NSOpenPanel()
        panel.title = "Choose External Drive or Plugin Folder"
        panel.message = "Select your external drive (or a folder on it) to scan for VST, VST3, AU, and Standalone plugins."
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")

        if panel.runModal() == .OK, let url = panel.url {
            settings.scanConfig.externalDrivePath = url.path
            settings.scanConfig.externalDriveName = url.lastPathComponent
            saveSettings()
            Task { await scanAll() }
        }
    }

    // MARK: - Classification (Manual + Online / AI)

    public func setManualFunctionType(_ newType: PluginFunctionType, for pluginID: String) {
        manualOverrides[pluginID] = newType
        store.saveManualOverrides(manualOverrides)

        if let idx = plugins.firstIndex(where: { $0.id == pluginID }) {
            plugins[idx].functionType = newType
            plugins[idx].classificationSource = .manual
        }
    }

    public func classifySinglePluginOnlineOrAI(_ pluginID: String) async {
        guard let idx = plugins.firstIndex(where: { $0.id == pluginID }) else { return }
        let target = plugins[idx]
        isRunningAIClassification = true
        statusBanner = "Identifying \(target.name) via \(settings.aiProvider.rawValue)…"

        let result = await classifier.classifyOnlineOrAI(plugin: target, settings: settings)
        if let updatedIndex = plugins.firstIndex(where: { $0.id == pluginID }) {
            plugins[updatedIndex].functionType = result.functionType
            plugins[updatedIndex].classificationSource = result.source
            if let summary = result.summary, !summary.isEmpty {
                plugins[updatedIndex].summary = summary
            }
        }

        if result.functionType != .uncategorized {
            classificationCache[pluginID] = CachedClassification(
                functionType: result.functionType,
                source: result.source,
                summary: result.summary
            )
            store.saveClassificationCache(classificationCache)
            statusBanner = "Classified \(target.name) as \(result.functionType.rawValue) (\(result.source.rawValue))."
        } else {
            statusBanner = "Could not automatically determine category for \(target.name). You can set it manually."
        }

        isRunningAIClassification = false
    }

    public func classifyUncategorizedOnlineOrAI() async {
        guard !isRunningAIClassification else { return }
        let targets = plugins.filter { $0.functionType == .uncategorized }
        guard !targets.isEmpty else {
            statusBanner = "All plugins are already categorized."
            return
        }

        isRunningAIClassification = true
        var classifiedCount = 0

        for (offset, target) in targets.enumerated() {
            statusBanner = "Identifying \(offset + 1)/\(targets.count): \(target.name)…"
            let result = await classifier.classifyOnlineOrAI(plugin: target, settings: settings)
            if result.functionType != .uncategorized {
                classifiedCount += 1
                if let idx = plugins.firstIndex(where: { $0.id == target.id }) {
                    plugins[idx].functionType = result.functionType
                    plugins[idx].classificationSource = result.source
                    if let summary = result.summary, !summary.isEmpty {
                        plugins[idx].summary = summary
                    }
                }
                classificationCache[target.id] = CachedClassification(
                    functionType: result.functionType,
                    source: result.source,
                    summary: result.summary
                )
            }
        }

        store.saveClassificationCache(classificationCache)
        isRunningAIClassification = false
        statusBanner = "Online/AI classification complete: categorized \(classifiedCount) of \(targets.count) plugins."
    }

    // MARK: - Update Checking & Hub App Actions

    public func checkAllUpdates() async {
        guard !isCheckingUpdates else { return }
        isCheckingUpdates = true
        statusBanner = "Checking for available plugin updates…"

        let snapshot = plugins
        var updatesFound = 0

        for (index, plugin) in snapshot.enumerated() {
            if let liveIdx = plugins.firstIndex(where: { $0.id == plugin.id }) {
                plugins[liveIdx].updateStatus = .checking
            }
            let status = await updateChecker.checkUpdate(for: plugin)
            if status.hasUpdateAvailable {
                updatesFound += 1
            }
            if let liveIdx = plugins.firstIndex(where: { $0.id == plugin.id }) {
                plugins[liveIdx].updateStatus = status
            }
            statusBanner = "Checked \(index + 1)/\(snapshot.count) plugins…"
        }

        isCheckingUpdates = false
        statusBanner = updatesFound > 0
            ? "Update check finished: \(updatesFound) plugin update\(updatesFound == 1 ? "" : "s") available."
            : "Update check finished: no direct updates pending (check Hub Apps for hub-managed vendors)."
    }

    public func checkUpdate(for pluginID: String) async {
        guard let idx = plugins.firstIndex(where: { $0.id == pluginID }) else { return }
        let target = plugins[idx]
        plugins[idx].updateStatus = .checking

        let status = await updateChecker.checkUpdate(for: target)
        if let updatedIdx = plugins.firstIndex(where: { $0.id == pluginID }) {
            plugins[updatedIdx].updateStatus = status
        }
    }

    public func openUpdateDestination(for plugin: AudioPlugin) {
        switch plugin.updateStatus {
        case .updateAvailable(_, let downloadURL, let releaseNotes):
            if let raw = downloadURL ?? releaseNotes, let url = URL(string: raw) {
                NSWorkspace.shared.open(url)
                return
            }
        case .managedByHub(_, let isInstalled, let appPath, let fallbackURL):
            if isInstalled, let appPath {
                let appURL = URL(fileURLWithPath: appPath)
                NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
                return
            }
            if let url = URL(string: fallbackURL) {
                NSWorkspace.shared.open(url)
                return
            }
        case .manualCheck(let websiteURL):
            if let websiteURL, let url = URL(string: websiteURL) {
                NSWorkspace.shared.open(url)
                return
            }
        default:
            break
        }

        if let info = plugin.manufacturerInfo {
            registry.openHubAppOrWebsite(for: info)
        } else {
            let query = "\(plugin.manufacturer) \(plugin.name) audio plugin update"
                .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let url = URL(string: "https://duckduckgo.com/?q=\(query)") {
                NSWorkspace.shared.open(url)
            }
        }
    }

    public func openManufacturerWebsite(for plugin: AudioPlugin) {
        if let urlString = plugin.manufacturerInfo?.websiteURL, let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        } else if let urlString = plugin.manufacturerInfo?.updatesURL, let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }

    public func revealInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        statusBanner = "Copied path to clipboard."
    }

    // MARK: - Deep Removal

    public func prepareUninstall(for plugin: AudioPlugin) async {
        statusBanner = "Scanning all related files for \(plugin.name)…"
        let plan = await uninstaller.buildPlan(for: plugin)
        activeUninstallPlan = plan
        statusBanner = nil
    }

    public func executeActiveUninstall() async {
        guard let plan = activeUninstallPlan else { return }
        isUninstalling = true
        let result = await uninstaller.execute(plan: plan)
        isUninstalling = false
        activeUninstallPlan = nil
        lastUninstallResult = result
        showUninstallResultAlert = true

        // Re-scan to reflect removed plugins cleanly
        await scanAll()
    }

    // MARK: - Settings Persistence

    public func saveSettings() {
        store.saveSettings(settings)
    }

    public func clearAICache() {
        classificationCache.removeAll()
        store.saveClassificationCache(classificationCache)
        statusBanner = "Cleared cached online/AI classifications."
    }

    // MARK: - Sorting Helper

    private func sort(plugins: [AudioPlugin], by order: PluginSortOrder) -> [AudioPlugin] {
        switch order {
        case .nameAsc:
            return plugins.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .manufacturerAsc:
            return plugins.sorted {
                let cmp = $0.manufacturer.localizedCaseInsensitiveCompare($1.manufacturer)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .functionAsc:
            return plugins.sorted {
                if $0.functionType != $1.functionType { return $0.functionType < $1.functionType }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .fileType:
            return plugins.sorted {
                let left = $0.formats.first ?? .aax
                let right = $1.formats.first ?? .aax
                if left != right { return left < right }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .installedNewest:
            return plugins.sorted { ($0.installedDate ?? .distantPast) > ($1.installedDate ?? .distantPast) }
        case .updatedNewest:
            return plugins.sorted { ($0.lastUpdatedDate ?? .distantPast) > ($1.lastUpdatedDate ?? .distantPast) }
        case .updateStatus:
            return plugins.sorted {
                if $0.updateStatus.sortPriority != $1.updateStatus.sortPriority {
                    return $0.updateStatus.sortPriority < $1.updateStatus.sortPriority
                }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .sizeDesc:
            return plugins.sorted { $0.totalSizeBytes > $1.totalSizeBytes }
        }
    }
}
