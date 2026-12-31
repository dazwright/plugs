import Foundation

/// Category of a file discovered for complete plugin removal.
public enum UninstallItemKind: String, Codable, Hashable, Sendable {
    case pluginBundle = "Plugin Bundle"
    case standaloneApp = "Standalone App"
    case preferences = "Preferences"
    case applicationSupport = "Application Support"
    case presets = "Presets"
    case caches = "Caches & State"

    public var systemImage: String {
        switch self {
        case .pluginBundle: return "puzzlepiece.extension.fill"
        case .standaloneApp: return "macwindow"
        case .preferences: return "gearshape"
        case .applicationSupport: return "folder.fill"
        case .presets: return "music.note"
        case .caches: return "archivebox"
        }
    }
}

/// A single file or directory proposed for removal.
public struct UninstallItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let path: String
    public let displayName: String
    public let kind: UninstallItemKind
    public let format: PluginFormat?
    public let sizeBytes: Int64
    public let requiresAdmin: Bool
    public var isSelected: Bool
    public let note: String?

    public init(
        path: String,
        displayName: String,
        kind: UninstallItemKind,
        format: PluginFormat? = nil,
        sizeBytes: Int64,
        requiresAdmin: Bool,
        isSelected: Bool = true,
        note: String? = nil
    ) {
        self.id = path
        self.path = path
        self.displayName = displayName
        self.kind = kind
        self.format = format
        self.sizeBytes = sizeBytes
        self.requiresAdmin = requiresAdmin
        self.isSelected = isSelected
        self.note = note
    }

    public var url: URL {
        URL(fileURLWithPath: path)
    }
}

/// Full removal plan presented to the user before moving items to Trash.
public struct UninstallPlan: Identifiable, Sendable {
    public let id: String
    public let plugin: AudioPlugin
    public var items: [UninstallItem]

    public init(plugin: AudioPlugin, items: [UninstallItem]) {
        self.id = plugin.id
        self.plugin = plugin
        self.items = items
    }

    public var selectedItems: [UninstallItem] {
        items.filter(\.isSelected)
    }

    public var totalSelectedBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.sizeBytes }
    }

    public var requiresAdminElevation: Bool {
        selectedItems.contains(where: \.requiresAdmin)
    }
}

/// Outcome of executing an uninstall plan.
public struct UninstallResult: Sendable {
    public let removedPaths: [String]
    public let failedItems: [(path: String, reason: String)]

    public var succeededCount: Int { removedPaths.count }
    public var failedCount: Int { failedItems.count }
    public var isCompleteSuccess: Bool { failedItems.isEmpty && !removedPaths.isEmpty }
}
