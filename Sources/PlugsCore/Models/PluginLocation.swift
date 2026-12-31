import Foundation

/// Where an audio plugin installation resides on disk.
public enum LibraryScope: Codable, Hashable, Sendable {
    case mainLibrary
    case userLibrary
    case applications
    case userApplications
    case externalDrive(volumeName: String)

    public var displayName: String {
        switch self {
        case .mainLibrary: return "Main Library"
        case .userLibrary: return "User Library"
        case .applications: return "Applications"
        case .userApplications: return "User Applications"
        case .externalDrive(let volumeName): return "External: \(volumeName)"
        }
    }

    public var systemImage: String {
        switch self {
        case .mainLibrary: return "internaldrive"
        case .userLibrary: return "person.crop.circle"
        case .applications, .userApplications: return "app.badge"
        case .externalDrive: return "externaldrive.fill"
        }
    }

    public var requiresAdminToRemove: Bool {
        switch self {
        case .mainLibrary, .applications:
            return true
        case .userLibrary, .userApplications, .externalDrive:
            return false
        }
    }

    public var isExternal: Bool {
        if case .externalDrive = self { return true }
        return false
    }
}

/// CPU architecture support detected from the plugin bundle's Mach-O binary.
public enum BinaryArchitecture: String, Codable, Hashable, Sendable {
    case universal = "Universal (Apple Silicon + Intel)"
    case appleSilicon = "Apple Silicon (arm64)"
    case intel = "Intel (x86_64)"
    case unknown = "Unknown"

    public var shortLabel: String {
        switch self {
        case .universal: return "Universal"
        case .appleSilicon: return "arm64"
        case .intel: return "x86_64"
        case .unknown: return "—"
        }
    }
}

/// A single concrete file/bundle on disk (e.g. one `.vst3`, one `.component`, or one `.app`).
public struct PluginInstallation: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let format: PluginFormat
    public let path: String
    public let fileName: String
    public let scope: LibraryScope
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

    public init(
        format: PluginFormat,
        path: String,
        fileName: String,
        scope: LibraryScope,
        bundleIdentifier: String?,
        version: String?,
        buildVersion: String?,
        installedDate: Date?,
        lastUpdatedDate: Date?,
        sizeBytes: Int64,
        architecture: BinaryArchitecture,
        sparkleFeedURL: String? = nil,
        rawAudioUnitType: String? = nil,
        rawVST3Subcategories: [String] = [],
        rawDescription: String? = nil
    ) {
        self.id = path
        self.format = format
        self.path = path
        self.fileName = fileName
        self.scope = scope
        self.bundleIdentifier = bundleIdentifier
        self.version = version
        self.buildVersion = buildVersion
        self.installedDate = installedDate
        self.lastUpdatedDate = lastUpdatedDate
        self.sizeBytes = sizeBytes
        self.architecture = architecture
        self.sparkleFeedURL = sparkleFeedURL
        self.rawAudioUnitType = rawAudioUnitType
        self.rawVST3Subcategories = rawVST3Subcategories
        self.rawDescription = rawDescription
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }

    public var displayVersion: String {
        if let version, !version.isEmpty {
            return version
        }
        if let buildVersion, !buildVersion.isEmpty {
            return buildVersion
        }
        return "Unknown"
    }
}
