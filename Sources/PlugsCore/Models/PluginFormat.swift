import Foundation
import SwiftUI

/// Supported audio plugin and standalone formats on macOS.
public enum PluginFormat: String, CaseIterable, Codable, Identifiable, Hashable, Sendable, Comparable {
    case au = "AU"
    case vst3 = "VST3"
    case vst = "VST"
    case standalone = "Standalone"
    case clap = "CLAP"
    case aax = "AAX"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .au: return "Audio Unit (AU)"
        case .vst3: return "VST3"
        case .vst: return "VST2"
        case .standalone: return "Standalone App"
        case .clap: return "CLAP"
        case .aax: return "AAX"
        }
    }

    public var shortLabel: String { rawValue }

    public var fileExtension: String {
        switch self {
        case .au: return "component"
        case .vst3: return "vst3"
        case .vst: return "vst"
        case .standalone: return "app"
        case .clap: return "clap"
        case .aax: return "aaxplugin"
        }
    }

    /// Standard relative path inside `/Library` or `~/Library`.
    public var standardLibrarySubpath: String? {
        switch self {
        case .au: return "Audio/Plug-Ins/Components"
        case .vst3: return "Audio/Plug-Ins/VST3"
        case .vst: return "Audio/Plug-Ins/VST"
        case .clap: return "Audio/Plug-Ins/CLAP"
        case .aax: return "Application Support/Avid/Audio/Plug-Ins"
        case .standalone: return nil
        }
    }

    public var systemImage: String {
        switch self {
        case .au: return "waveform.circle.fill"
        case .vst3: return "slider.horizontal.3"
        case .vst: return "dial.medium.fill"
        case .standalone: return "macwindow"
        case .clap: return "square.stack.3d.up.fill"
        case .aax: return "tuningfork"
        }
    }

    public var tintColor: Color {
        switch self {
        case .au: return .blue
        case .vst3: return .purple
        case .vst: return .indigo
        case .standalone: return .teal
        case .clap: return .orange
        case .aax: return .pink
        }
    }

    public static func from(fileExtension ext: String) -> PluginFormat? {
        switch ext.lowercased() {
        case "component": return .au
        case "vst3": return .vst3
        case "vst": return .vst
        case "app": return .standalone
        case "clap": return .clap
        case "aaxplugin": return .aax
        default: return nil
        }
    }

    private var sortOrder: Int {
        switch self {
        case .au: return 0
        case .vst3: return 1
        case .vst: return 2
        case .standalone: return 3
        case .clap: return 4
        case .aax: return 5
        }
    }

    public static func < (lhs: PluginFormat, rhs: PluginFormat) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}
