import Foundation

/// How a plugin's function type was determined.
public enum ClassificationSource: String, Codable, Hashable, Sendable {
    case manual = "Manual"
    case metadata = "Bundle Metadata"
    case catalog = "Built-in Catalog"
    case rules = "Smart Rules"
    case online = "Online Lookup"
    case ai = "AI Classification"
    case unknown = "Uncategorized"
}

/// Update status for a plugin.
public enum UpdateStatus: Codable, Hashable, Sendable {
    case unchecked
    case checking
    case upToDate(latestVersion: String?)
    case updateAvailable(latestVersion: String, downloadURL: String?, releaseNotes: String?)
    case managedByHub(hubName: String, isInstalled: Bool, appPath: String?, fallbackURL: String)
    case manualCheck(websiteURL: String?)
    case error(String)

    public var badgeText: String {
        switch self {
        case .unchecked: return "Not Checked"
        case .checking: return "Checking…"
        case .upToDate: return "Up to Date"
        case .updateAvailable(let latest, _, _): return "Update \(latest)"
        case .managedByHub(let hubName, _, _, _): return hubName
        case .manualCheck: return "Check Site"
        case .error: return "Check Failed"
        }
    }

    public var hasUpdateAvailable: Bool {
        if case .updateAvailable = self { return true }
        return false
    }

    public var sortPriority: Int {
        switch self {
        case .updateAvailable: return 0
        case .managedByHub: return 1
        case .manualCheck: return 2
        case .upToDate: return 3
        case .checking: return 4
        case .unchecked: return 5
        case .error: return 6
        }
    }
}

/// Unified representation of an audio plugin combining all its installed formats (VST, VST3, AU, Standalone, etc.).
public struct AudioPlugin: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var manufacturer: String
    public var functionType: PluginFunctionType
    public var classificationSource: ClassificationSource
    public var summary: String?
    public var installations: [PluginInstallation]
    public var updateStatus: UpdateStatus
    public var manufacturerInfo: ManufacturerInfo?

    public init(
        id: String,
        name: String,
        manufacturer: String,
        functionType: PluginFunctionType = .uncategorized,
        classificationSource: ClassificationSource = .unknown,
        summary: String? = nil,
        installations: [PluginInstallation],
        updateStatus: UpdateStatus = .unchecked,
        manufacturerInfo: ManufacturerInfo? = nil
    ) {
        self.id = id
        self.name = name
        self.manufacturer = manufacturer
        self.functionType = functionType
        self.classificationSource = classificationSource
        self.summary = summary
        self.installations = installations.sorted { $0.format < $1.format }
        self.updateStatus = updateStatus
        self.manufacturerInfo = manufacturerInfo
    }

    /// Unique sorted list of installed formats.
    public var formats: [PluginFormat] {
        Array(Set(installations.map(\.format))).sorted()
    }

    /// Unique library scopes where this plugin has files.
    public var scopes: [LibraryScope] {
        var seen = Set<LibraryScope>()
        var result: [LibraryScope] = []
        for install in installations {
            if seen.insert(install.scope).inserted {
                result.append(install.scope)
            }
        }
        return result
    }

    /// Best known version string across installed formats.
    public var installedVersion: String {
        let versions = installations.compactMap { $0.version }.filter { !$0.isEmpty }
        if let highest = versions.max(by: { SemanticVersion.compare($0, $1) == .orderedAscending }) {
            return highest
        }
        let builds = installations.compactMap { $0.buildVersion }.filter { !$0.isEmpty }
        return builds.first ?? "Unknown"
    }

    /// Earliest creation/install date across formats.
    public var installedDate: Date? {
        installations.compactMap(\.installedDate).min()
    }

    /// Most recent modification/update date across formats.
    public var lastUpdatedDate: Date? {
        installations.compactMap(\.lastUpdatedDate).max()
    }

    /// Total disk footprint across all formats.
    public var totalSizeBytes: Int64 {
        installations.reduce(0) { $0 + $1.sizeBytes }
    }

    /// Primary file location for quick display.
    public var primaryPath: String {
        installations.first?.path ?? ""
    }

    /// All distinct bundle identifiers associated with this plugin.
    public var bundleIdentifiers: [String] {
        Array(Set(installations.compactMap(\.bundleIdentifier))).sorted()
    }

    /// First Sparkle appcast feed URL found in any installed format.
    public var sparkleFeedURL: String? {
        installations.compactMap(\.sparkleFeedURL).first
    }

    /// Whether any format is installed on an external drive.
    public var isOnExternalDrive: Bool {
        installations.contains { $0.scope.isExternal }
    }

    /// Primary architecture summary.
    public var architectureSummary: BinaryArchitecture {
        let archs = Set(installations.map(\.architecture))
        if archs.contains(.universal) { return .universal }
        if archs.contains(.appleSilicon) && archs.contains(.intel) { return .universal }
        if archs.contains(.appleSilicon) { return .appleSilicon }
        if archs.contains(.intel) { return .intel }
        return .unknown
    }
}
