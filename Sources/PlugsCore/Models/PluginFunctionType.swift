import Foundation
import SwiftUI

/// Musical / signal-processing function category of an audio plugin.
public enum PluginFunctionType: String, CaseIterable, Codable, Identifiable, Hashable, Sendable, Comparable {
    case delay = "Delay"
    case reverb = "Reverb"
    case filter = "Filter"
    case eq = "EQ"
    case dynamics = "Compressor / Dynamics"
    case distortion = "Saturation / Distortion"
    case modulation = "Modulation"
    case synth = "Synthesizer"
    case sampler = "Sampler / Rompler"
    case sequencer = "Sequencer / Arp"
    case drums = "Drums / Percussion"
    case pitch = "Pitch / Tuning"
    case spatial = "Spatial / Stereo"
    case amp = "Amp / Guitar"
    case multiFX = "Multi-FX"
    case midi = "MIDI Utility"
    case utility = "Metering / Utility"
    case vocal = "Vocal / Restoration"
    case uncategorized = "Uncategorized"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .delay: return "waveform.path.ecg"
        case .reverb: return "dot.radiowaves.left.and.right"
        case .filter: return "line.3.horizontal.decrease.circle"
        case .eq: return "slider.vertical.3"
        case .dynamics: return "gauge.with.needle"
        case .distortion: return "flame"
        case .modulation: return "water.waves"
        case .synth: return "pianokeys"
        case .sampler: return "square.grid.3x3.fill"
        case .sequencer: return "music.note.list"
        case .drums: return "circle.grid.2x2.fill"
        case .pitch: return "tuningfork"
        case .spatial: return "cube.transparent"
        case .amp: return "speaker.wave.3.fill"
        case .multiFX: return "dial.high.fill"
        case .midi: return "cable.connector"
        case .utility: return "chart.bar.xaxis"
        case .vocal: return "mic.fill"
        case .uncategorized: return "questionmark.circle"
        }
    }

    public var tintColor: Color {
        switch self {
        case .delay: return .cyan
        case .reverb: return .blue
        case .filter: return .mint
        case .eq: return .green
        case .dynamics: return .orange
        case .distortion: return .red
        case .modulation: return .teal
        case .synth: return .purple
        case .sampler: return .indigo
        case .sequencer: return .pink
        case .drums: return .brown
        case .pitch: return .yellow
        case .spatial: return .blue
        case .amp: return .orange
        case .multiFX: return .purple
        case .midi: return .gray
        case .utility: return .secondary
        case .vocal: return .pink
        case .uncategorized: return .secondary
        }
    }

    /// Parses a free-form string (from AI or metadata) into the closest function category.
    public static func parse(from raw: String) -> PluginFunctionType? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalized.isEmpty { return nil }

        for candidate in PluginFunctionType.allCases {
            if candidate.rawValue.lowercased() == normalized {
                return candidate
            }
        }

        if normalized.contains("delay") || normalized.contains("echo") { return .delay }
        if normalized.contains("reverb") || normalized.contains("shimmer") || normalized.contains("room") || normalized.contains("hall") { return .reverb }
        if normalized.contains("filter") || normalized.contains("wah") || normalized.contains("formant") { return .filter }
        if normalized.contains("eq") || normalized.contains("equaliz") { return .eq }
        if normalized.contains("comp") || normalized.contains("limit") || normalized.contains("dynamic") || normalized.contains("gate") || normalized.contains("transient") || normalized.contains("maxim") { return .dynamics }
        if normalized.contains("distort") || normalized.contains("saturat") || normalized.contains("overdrive") || normalized.contains("fuzz") || normalized.contains("bitcrush") || normalized.contains("tape") || normalized.contains("lo-fi") || normalized.contains("lofi") { return .distortion }
        if normalized.contains("modulat") || normalized.contains("chorus") || normalized.contains("flang") || normalized.contains("phaser") || normalized.contains("tremolo") || normalized.contains("vibrato") || normalized.contains("rotary") { return .modulation }
        if normalized.contains("sequenc") || normalized.contains("arp") || normalized.contains("rhythm") || normalized.contains("step") || normalized.contains("chord") { return .sequencer }
        if normalized.contains("drum") || normalized.contains("percuss") || normalized.contains("beat") || normalized.contains("kick") || normalized.contains("snare") { return .drums }
        if normalized.contains("sampl") || normalized.contains("rompl") || normalized.contains("kontakt") || normalized.contains("orchestr") || normalized.contains("piano") || normalized.contains("strings") || normalized.contains("bass") { return .sampler }
        if normalized.contains("synth") || normalized.contains("instrument") || normalized.contains("oscillat") || normalized.contains("wavetable") || normalized.contains("modular") { return .synth }
        if normalized.contains("pitch") || normalized.contains("tune") || normalized.contains("harmon") || normalized.contains("autotune") || normalized.contains("shifter") { return .pitch }
        if normalized.contains("spatial") || normalized.contains("stereo") || normalized.contains("pan") || normalized.contains("binaural") || normalized.contains("surround") || normalized.contains("widener") { return .spatial }
        if normalized.contains("amp") || normalized.contains("guitar") || normalized.contains("cabinet") || normalized.contains("pedal") { return .amp }
        if normalized.contains("multi") || normalized.contains("channel strip") || normalized.contains("suite") || normalized.contains("creative") { return .multiFX }
        if normalized.contains("midi") { return .midi }
        if normalized.contains("vocal") || normalized.contains("de-ess") || normalized.contains("deess") || normalized.contains("noise") || normalized.contains("restor") || normalized.contains("repair") { return .vocal }
        if normalized.contains("meter") || normalized.contains("analyz") || normalized.contains("util") || normalized.contains("tool") || normalized.contains("gain") || normalized.contains("scope") || normalized.contains("loudness") { return .utility }

        return nil
    }

    public static func < (lhs: PluginFunctionType, rhs: PluginFunctionType) -> Bool {
        if lhs == .uncategorized { return false }
        if rhs == .uncategorized { return true }
        return lhs.rawValue < rhs.rawValue
    }
}
