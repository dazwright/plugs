import Foundation

/// Outcome of classifying a plugin's musical/processing function type.
public struct ClassificationResult: Sendable {
    public let functionType: PluginFunctionType
    public let source: ClassificationSource
    public let summary: String?
}

/// Multi-layer audio plugin function classifier:
/// 1. Bundle metadata (VST3 `moduleinfo.json` subcategories + AU `AudioComponents` type & description)
/// 2. Curated catalog of popular plugins (BLEASS, NI, Klevgrand, FabFilter, Valhalla, Soundtoys, etc.)
/// 3. Smart keyword rules
/// 4. Online web lookup (DuckDuckGo / Wikipedia — no API key required)
/// 5. AI classification (Google Gemini Interactions API `gemini-helium` or OpenAI-compatible/Ollama)
public final class FunctionClassifier: Sendable {
    public static let shared = FunctionClassifier()

    public init() {}

    // MARK: - Local Classification (Instant, Offline)

    public func classifyLocally(
        name: String,
        manufacturer: String,
        installations: [PluginInstallation]
    ) -> ClassificationResult {
        let lowerName = name.lowercased()

        // 1. Curated plugin catalog (highest accuracy for well-known titles)
        for (keyword, entry) in Self.curatedPluginCatalog {
            if lowerName.contains(keyword) {
                return ClassificationResult(
                    functionType: entry.type,
                    source: .catalog,
                    summary: entry.summary
                )
            }
        }

        // 2. VST3 `moduleinfo.json` Sub Categories (e.g. ["Fx", "Delay"], ["Instrument", "Synth"])
        let vst3Subs = installations.flatMap(\.rawVST3Subcategories)
        if let fromVST3 = classifyFromVST3Subcategories(vst3Subs) {
            return ClassificationResult(
                functionType: fromVST3,
                source: .metadata,
                summary: installations.compactMap(\.rawDescription).first
            )
        }

        // 3. Keyword rules on plugin name + AU description
        let combinedText = ([name] + installations.compactMap(\.rawDescription)).joined(separator: " ")
        if let fromRules = classifyByKeywordRules(text: combinedText) {
            return ClassificationResult(
                functionType: fromRules,
                source: .rules,
                summary: installations.compactMap(\.rawDescription).first
            )
        }

        // 4. Broad AU component type fallback (aumu -> Synth, aumi -> MIDI Utility)
        let auTypes = installations.compactMap(\.rawAudioUnitType)
        if auTypes.contains("aumi") {
            return ClassificationResult(functionType: .midi, source: .metadata, summary: "Audio Unit MIDI Processor")
        }
        if auTypes.contains("aumu") {
            return ClassificationResult(functionType: .synth, source: .metadata, summary: "Audio Unit Instrument")
        }

        return ClassificationResult(
            functionType: .uncategorized,
            source: .unknown,
            summary: installations.compactMap(\.rawDescription).first
        )
    }

    // MARK: - Online & AI Classification

    /// Runs an AI check (Gemini or OpenAI-compatible) if configured, or falls back to a public online web lookup.
    public func classifyOnlineOrAI(
        plugin: AudioPlugin,
        settings: PlugsSettings
    ) async -> ClassificationResult {
        switch settings.aiProvider {
        case .gemini:
            let key = settings.geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty {
                if let aiResult = try? await classifyWithGemini(
                    plugin: plugin,
                    apiKey: key,
                    model: settings.geminiModel.isEmpty ? "gemini-helium" : settings.geminiModel
                ) {
                    return aiResult
                }
            }
            // Fallback to no-key online web lookup if API key isn't entered yet
            if let webResult = await classifyWithWebLookup(plugin: plugin) {
                return webResult
            }

        case .openAICompatible:
            let baseURL = settings.openAIBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = settings.openAIAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if !baseURL.isEmpty {
                if let aiResult = try? await classifyWithOpenAICompatible(
                    plugin: plugin,
                    baseURL: baseURL,
                    apiKey: key,
                    model: settings.openAIModel.isEmpty ? "gpt-4o-mini" : settings.openAIModel
                ) {
                    return aiResult
                }
            }
            if let webResult = await classifyWithWebLookup(plugin: plugin) {
                return webResult
            }

        case .onlineOnly:
            if let webResult = await classifyWithWebLookup(plugin: plugin) {
                return webResult
            }
        }

        // Preserve existing classification if online/AI lookup returned nothing conclusive
        return ClassificationResult(
            functionType: plugin.functionType,
            source: plugin.classificationSource,
            summary: plugin.summary
        )
    }

    // MARK: - Gemini Interactions API (v1)

    private func classifyWithGemini(
        plugin: AudioPlugin,
        apiKey: String,
        model: String
    ) async throws -> ClassificationResult? {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1/interactions") else {
            return nil
        }

        let prompt = buildAIPrompt(for: plugin)
        let payload: [String: Any] = [
            "model": model,
            "input": prompt,
            "store": false
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return nil
        }

        // Parse Interactions API `steps` -> trailing `model_output` text content
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let steps = json["steps"] as? [[String: Any]]
        else {
            return nil
        }

        let modelTexts: [String] = steps.compactMap { step in
            guard (step["type"] as? String) == "model_output",
                  let content = step["content"] as? [[String: Any]]
            else { return nil }
            let parts = content.compactMap { item -> String? in
                guard (item["type"] as? String) == "text" else { return nil }
                return item["text"] as? String
            }
            return parts.joined()
        }

        guard let rawText = modelTexts.last, !rawText.isEmpty else {
            return nil
        }

        return parseAIJSONResponse(rawText)
    }

    // MARK: - OpenAI-Compatible / Local Ollama API

    private func classifyWithOpenAICompatible(
        plugin: AudioPlugin,
        baseURL: String,
        apiKey: String,
        model: String
    ) async throws -> ClassificationResult? {
        let trimmedBase = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        guard let url = URL(string: "\(trimmedBase)/chat/completions") else {
            return nil
        }

        let prompt = buildAIPrompt(for: plugin)
        let payload: [String: Any] = [
            "model": model,
            "temperature": 0.1,
            "messages": [
                ["role": "system", "content": "You classify macOS audio plugins into a single category and respond ONLY with compact JSON."],
                ["role": "user", "content": prompt]
            ]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return nil
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String
        else {
            return nil
        }

        return parseAIJSONResponse(content)
    }

    // MARK: - No-Key Online Web Lookup (DuckDuckGo Instant Answer + Wikipedia)

    private func classifyWithWebLookup(plugin: AudioPlugin) async -> ClassificationResult? {
        let queryString = "\(plugin.manufacturer) \(plugin.name) audio plugin"
        guard let encoded = queryString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://api.duckduckgo.com/?q=\(encoded)&format=json&no_html=1&skip_disambig=1")
        else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Plugs-macOS/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        var snippets: [String] = []
        if let abstract = json["AbstractText"] as? String, !abstract.isEmpty {
            snippets.append(abstract)
        }
        if let related = json["RelatedTopics"] as? [[String: Any]] {
            for topic in related.prefix(3) {
                if let text = topic["Text"] as? String, !text.isEmpty {
                    snippets.append(text)
                }
            }
        }

        let combined = snippets.joined(separator: " ")
        guard !combined.isEmpty else { return nil }

        if let detected = classifyByKeywordRules(text: combined) {
            let shortSummary = snippets.first.map { String($0.prefix(180)) }
            return ClassificationResult(
                functionType: detected,
                source: .online,
                summary: shortSummary
            )
        }

        return nil
    }

    // MARK: - Prompt & Parsing Helpers

    private func buildAIPrompt(for plugin: AudioPlugin) -> String {
        let allowed = PluginFunctionType.allCases
            .filter { $0 != .uncategorized }
            .map(\.rawValue)
            .joined(separator: ", ")

        let formats = plugin.formats.map(\.rawValue).joined(separator: ", ")
        let bundleIDs = plugin.bundleIdentifiers.joined(separator: ", ")
        let auTypes = Array(Set(plugin.installations.compactMap(\.rawAudioUnitType))).joined(separator: ", ")
        let vst3Subs = Array(Set(plugin.installations.flatMap(\.rawVST3Subcategories))).joined(separator: ", ")

        return """
        Classify this macOS audio plugin into exactly ONE category from the allowed list below.
        Allowed categories: [\(allowed)]

        Plugin Name: \(plugin.name)
        Manufacturer: \(plugin.manufacturer)
        Installed Formats: \(formats)
        Bundle IDs: \(bundleIDs.isEmpty ? "Unknown" : bundleIDs)
        AU Type Codes: \(auTypes.isEmpty ? "None" : auTypes)
        VST3 Subcategories: \(vst3Subs.isEmpty ? "None" : vst3Subs)

        Respond ONLY with valid JSON in this exact format:
        {"functionType": "<one category from the allowed list>", "summary": "<one concise sentence describing what this plugin does>"}
        """
    }

    public func parseAIJSONResponse(_ rawText: String) -> ClassificationResult? {
        let cleaned = rawText
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Extract JSON object bounds even if the model added brief surrounding text
        guard let start = cleaned.firstIndex(of: "{"),
              let end = cleaned.lastIndex(of: "}")
        else {
            if let fallback = PluginFunctionType.parse(from: cleaned) {
                return ClassificationResult(functionType: fallback, source: .ai, summary: nil)
            }
            return nil
        }

        let jsonSlice = String(cleaned[start...end])
        guard let data = jsonSlice.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let categoryStr = obj["functionType"] as? String,
              let parsedType = PluginFunctionType.parse(from: categoryStr)
        else {
            return nil
        }

        let summary = (obj["summary"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ClassificationResult(functionType: parsedType, source: .ai, summary: summary)
    }

    // MARK: - Metadata & Rules Helpers

    public func classifyFromVST3Subcategories(_ subcategories: [String]) -> PluginFunctionType? {
        let joined = subcategories.joined(separator: " ").lowercased()
        guard !joined.isEmpty else { return nil }

        if joined.contains("delay") { return .delay }
        if joined.contains("reverb") { return .reverb }
        if joined.contains("filter") { return .filter }
        if joined.contains("eq") { return .eq }
        if joined.contains("dynamics") { return .dynamics }
        if joined.contains("distortion") { return .distortion }
        if joined.contains("modulation") { return .modulation }
        if joined.contains("spatial") || joined.contains("surround") { return .spatial }
        if joined.contains("pitch") { return .pitch }
        if joined.contains("drum") { return .drums }
        if joined.contains("sampler") { return .sampler }
        if joined.contains("synth") { return .synth }
        if joined.contains("restoration") { return .vocal }
        if joined.contains("analyzer") || joined.contains("tools") { return .utility }
        if joined.contains("midi") { return .midi }
        return nil
    }

    public func classifyByKeywordRules(text: String) -> PluginFunctionType? {
        let lower = text.lowercased()

        let orderedRules: [(PluginFunctionType, [String])] = [
            (.delay, ["delay", "echo", "echoboy", "timeless", "replika", "repeater", "dub", "tap delay", "bucket brigade", "bbd"]),
            (.reverb, ["reverb", "shimmer", "raum", "valhallavintage", "valhallaroom", "valhallaplate", "supermassive", "blackhole", "spring verb", "plate verb", "convolution", "ir1"]),
            (.sequencer, ["sequencer", "arpeggiator", "arp", "cthulhu", "stepic", "playbeat", "riffer", "chord", "polyrhythm", "euclidean", "gatekeeper"]),
            (.filter, ["filter", "volcano", "filterfreak", "autofilt", "autofilter", "wah", "formant", "resonant", "lowpass", "highpass"]),
            (.eq, ["pro-q", "equalizer", "equaliser", "eq ", " eq", "-eq", "pultec", "kirchhoff", "nova", "slickeq", "neve 1073", "1073", "curve eq"]),
            (.dynamics, ["compressor", "pro-c", "pro-l", "pro-mb", "pro-g", "limiter", "maximizer", "la-2a", "la2a", "1176", "ssl comp", "bus comp", "korvpressor", "supercharger", "transient", "gate", "ott", "de-esser", "deesser", "duck", "kickstart", "soothe"]),
            (.distortion, ["saturn", "decapitator", "distortion", "saturat", "overdrive", "fuzz", "tape", "cassette", "degrader", "bitcrush", "crusher", "reamp", "thermal", "rift", "trash", "lo-fi", "lofi", "rc-20", "tupe", "tube"]),
            (.modulation, ["chorus", "flanger", "phaser", "phasis", "tremolo", "vibrato", "rotary", "microshift", "dimension", "ensemble", "shaperbox", "lfo tool", "movement", "portal", "infiltrator"]),
            (.drums, ["drum", "battery", "addictive drums", "superior drummer", "ezdrummer", "skaka", "oneshot", "kick 2", "kick 3", "xo", "atlas", "percussion", "808", "909", "drumcomputer"]),
            (.amp, ["guitar rig", "amplitube", "stark", "amp ", "amplifier", "neural dsp", "archetype", "bias fx", "helix", "tonex", "cabinet", "pedalboard"]),
            (.pitch, ["pitch", "auto-tune", "autotune", "melodyne", "little alterboy", "alterboy", "harmonizer", "octaver", "pitch monster", "waves tune", "vocoder", "ovox"]),
            (.spatial, ["pana", "panman", "panner", "binaural", "stereo", "widener", "imager", "spreader", "spatial", "dearvr", "ambisonic"]),
            (.vocal, ["vocal", "nectar", "rx ", "denoiser", "de-noise", "dereverb", "voice", "clarity vx", "breath"]),
            (.sampler, ["kontakt", "sampler", "omnisphere", "keyscape", "trilian", "falcon", "halion", "labs", "spitfire", "piano", "organ", "strings", "brass", "rompler", "tomofon"]),
            (.synth, ["synth", "massive", "fm8", "absynth", "reaktor", "monark", "serum", "vital", "pigments", "diva", "zebra", "repro", "hive", "surge", "dexed", "odin", "phase plant", "analog lab", "mini v", "prophet", "juno", "jupiter", "dx7", "alpha", "omega", "monolit", "dragonfly", "wavetable", "modular"]),
            (.multiFX, ["multi-fx", "multifx", "effectrix", "turnado", "looperator", "snap heap", "multipass", "guitar rig", "channel strip", "console", "neutron", "ozone"]),
            (.midi, ["midi", "scaler", "captain", "ripchord", "midishaper"]),
            (.utility, ["meter", "analyzer", "analyser", "span", "insight", "loudness", "lufs", "scope", "oscilloscope", "tuner", "utility", "gain", "trim", "mixcheck"])
        ]

        for (category, keywords) in orderedRules {
            for kw in keywords {
                if lower.contains(kw) {
                    return category
                }
            }
        }
        return nil
    }

    // MARK: - Curated Popular Plugin Catalog

    private struct CatalogEntry: Sendable {
        let type: PluginFunctionType
        let summary: String
    }

    private static let curatedPluginCatalog: [(String, CatalogEntry)] = [
        // BLEASS
        ("bleass delay", CatalogEntry(type: .delay, summary: "Creative stereo delay with built-in filter and frequency shifter.")),
        ("bleass filter", CatalogEntry(type: .filter, summary: "Multi-mode stereo filter with LFO and envelope follower modulation.")),
        ("bleass sequencer", CatalogEntry(type: .sequencer, summary: "Polyphonic step sequencer and rhythmic pattern generator.")),
        ("bleass arpeggiator", CatalogEntry(type: .sequencer, summary: "Creative MIDI arpeggiator with polyrhythmic pattern controls.")),
        ("bleass shimmer", CatalogEntry(type: .reverb, summary: "Pitch-shifted shimmer reverb effect.")),
        ("bleass reverb", CatalogEntry(type: .reverb, summary: "Algorithmic stereo reverb with freeze and modulation.")),
        ("bleass alpha", CatalogEntry(type: .synth, summary: "Polyphonic virtual analog synthesizer.")),
        ("bleass omega", CatalogEntry(type: .synth, summary: "4-operator FM synthesizer with waveshaping.")),
        ("bleass monolit", CatalogEntry(type: .synth, summary: "Monophonic analog-style synthesizer.")),
        ("bleass megalit", CatalogEntry(type: .synth, summary: "High-impact polyphonic wavetable and analog synthesizer.")),
        ("bleass dragonfly", CatalogEntry(type: .modulation, summary: "Tremolo and stereo modulation processor.")),
        ("bleass chorus", CatalogEntry(type: .modulation, summary: "Two-stage stereo chorus effect.")),
        ("bleass flanger", CatalogEntry(type: .modulation, summary: "Stereo flanger with resonant feedback.")),
        ("bleass phaser", CatalogEntry(type: .modulation, summary: "Multi-stage analog-style phaser.")),
        ("bleass saturator", CatalogEntry(type: .distortion, summary: "Multi-mode analog warmth and waveshaping saturator.")),
        ("bleass slow machine", CatalogEntry(type: .multiFX, summary: "Tape-stop and slow-down creative effect.")),
        ("bleass fusion", CatalogEntry(type: .multiFX, summary: "Modular multi-effect processor.")),
        ("bleass motion fx", CatalogEntry(type: .multiFX, summary: "Sequenced filter, pan, pitch, and tape-stop multi-FX.")),
        ("bleass voices", CatalogEntry(type: .pitch, summary: "Vocal pitch-shifter and harmonizer.")),

        // Klevgrand
        ("korvpressor", CatalogEntry(type: .dynamics, summary: "Adaptive smart compressor and limiter with visual feedback.")),
        ("daw cassette", CatalogEntry(type: .distortion, summary: "1980s cassette tape deck saturation and flutter emulation.")),
        ("daw lp", CatalogEntry(type: .distortion, summary: "Vinyl record player tone, noise, and distortion simulator.")),
        ("degrader", CatalogEntry(type: .distortion, summary: "Resampler and bitcrusher lo-fi processor.")),
        ("reamp", CatalogEntry(type: .distortion, summary: "Complex spectral analog gear saturation modeler.")),
        ("stark", CatalogEntry(type: .amp, summary: "Guitar amplifier, cabinet, room, and pedalboard simulator.")),
        ("pana", CatalogEntry(type: .spatial, summary: "Psychoacoustic natural stereo panning tool.")),
        ("skaka", CatalogEntry(type: .drums, summary: "Sample-based shaker and hand percussion sequencer.")),
        ("oneshot", CatalogEntry(type: .drums, summary: "Multi-layered acoustic and electronic drum sampler.")),
        ("ting", CatalogEntry(type: .drums, summary: "Household object percussion instrument.")),
        ("tomofon", CatalogEntry(type: .synth, summary: "Audio-model virtual instrument using wavetable-like audio models.")),
        ("pipa", CatalogEntry(type: .synth, summary: "Expressive vocal synthesizer.")),
        ("modley", CatalogEntry(type: .delay, summary: "Modular multi-FX delay with insertable effect blocks.")),
        ("luxeverb", CatalogEntry(type: .reverb, summary: "Lush algorithmic stereo reverb.")),
        ("kleverb", CatalogEntry(type: .reverb, summary: "Algorithmic room, chamber, and hall reverb.")),
        ("fosfat", CatalogEntry(type: .drums, summary: "Transient-triggered sub-bass and tone enhancer for drums.")),
        ("gaffel", CatalogEntry(type: .utility, summary: "Synchronized multi-band frequency splitter.")),

        // Native Instruments
        ("massive x", CatalogEntry(type: .synth, summary: "Flagship wavetable synthesizer with modular routing.")),
        ("massive", CatalogEntry(type: .synth, summary: "Classic wavetable synthesizer.")),
        ("kontakt", CatalogEntry(type: .sampler, summary: "Industry-standard multi-sampled instrument platform.")),
        ("battery", CatalogEntry(type: .drums, summary: "Cell-based electronic and acoustic drum sampler.")),
        ("reaktor", CatalogEntry(type: .synth, summary: "Modular DSP studio for synths, samplers, and effects.")),
        ("fm8", CatalogEntry(type: .synth, summary: "8-operator FM synthesizer.")),
        ("absynth", CatalogEntry(type: .synth, summary: "Semi-modular ambient and sound-design synthesizer.")),
        ("raum", CatalogEntry(type: .reverb, summary: "Creative algorithmic reverb from grounded to cosmic spaces.")),
        ("replika", CatalogEntry(type: .delay, summary: "Multi-mode modern, vintage digital, and diffusion delay.")),
        ("phasis", CatalogEntry(type: .modulation, summary: "Classic phaser with modern spread and ultra modes.")),
        ("choral", CatalogEntry(type: .modulation, summary: "Multi-mode stereo chorus ensemble.")),
        ("flair", CatalogEntry(type: .modulation, summary: "Harmonic voice flanger.")),
        ("guitar rig", CatalogEntry(type: .amp, summary: "Modular amp, cabinet, and studio effects rack.")),
        ("supercharger", CatalogEntry(type: .dynamics, summary: "Tube compressor with character and saturation controls.")),
        ("transient master", CatalogEntry(type: .dynamics, summary: "Attack and sustain transient shaper.")),
        ("solid bus comp", CatalogEntry(type: .dynamics, summary: "British console bus compressor.")),

        // FabFilter / Valhalla / Soundtoys / Xfer / Arturia
        ("pro-q", CatalogEntry(type: .eq, summary: "Surgical dynamic equalizer with spectrum analyzer.")),
        ("pro-c", CatalogEntry(type: .dynamics, summary: "Versatile studio compressor with multiple styles.")),
        ("pro-l", CatalogEntry(type: .dynamics, summary: "True-peak brickwall mastering limiter.")),
        ("pro-r", CatalogEntry(type: .reverb, summary: "Musical algorithmic reverb with decay-rate EQ.")),
        ("pro-mb", CatalogEntry(type: .dynamics, summary: "Multiband compressor and expander.")),
        ("pro-g", CatalogEntry(type: .dynamics, summary: "Flexible gate and expander.")),
        ("pro-ds", CatalogEntry(type: .vocal, summary: "Intelligent single-vocal and all-round de-esser.")),
        ("timeless", CatalogEntry(type: .delay, summary: "Vintage tape delay with filters and extensive modulation.")),
        ("volcano", CatalogEntry(type: .filter, summary: "Creative multi-filter effect with modulation matrix.")),
        ("saturn", CatalogEntry(type: .distortion, summary: "Multiband distortion, saturation, and amp modeling.")),
        ("valhallavintageverb", CatalogEntry(type: .reverb, summary: "Classic 1970s/1980s digital hardware reverb algorithms.")),
        ("valhalladelay", CatalogEntry(type: .delay, summary: "Tape, BBD, digital, and pitch delay processor.")),
        ("valhallasupermassive", CatalogEntry(type: .reverb, summary: "Massive feedback-delay reverb and echo engine.")),
        ("valhallaroom", CatalogEntry(type: .reverb, summary: "True stereo algorithmic room reverb.")),
        ("valhallashimmer", CatalogEntry(type: .reverb, summary: "Pitch-shifted ambient shimmer reverb.")),
        ("echoboy", CatalogEntry(type: .delay, summary: "Analog, tape, and studio echo styles.")),
        ("decapitator", CatalogEntry(type: .distortion, summary: "Analog hardware saturation and distortion modeler.")),
        ("filterfreak", CatalogEntry(type: .filter, summary: "Rhythmic analog resonant filter.")),
        ("microshift", CatalogEntry(type: .modulation, summary: "Stereo pitch-shift vocal and instrument widener.")),
        ("little alterboy", CatalogEntry(type: .pitch, summary: "Formant and pitch manipulation tool.")),
        ("crystallizer", CatalogEntry(type: .delay, summary: "Granular reverse pitch-shifting echo.")),
        ("serum", CatalogEntry(type: .synth, summary: "High-definition wavetable synthesizer.")),
        ("vital", CatalogEntry(type: .synth, summary: "Spectral warping wavetable synthesizer.")),
        ("pigments", CatalogEntry(type: .synth, summary: "Polychrome wavetable, analog, harmonic, and sample synthesizer.")),
        ("shaperbox", CatalogEntry(type: .multiFX, summary: "Drawable LFO multi-effect for time, filter, volume, and drive.")),
        ("soothe", CatalogEntry(type: .dynamics, summary: "Dynamic resonance suppressor.")),
        ("rc-20", CatalogEntry(type: .distortion, summary: "Retro color lo-fi multi-effect with noise, wobble, and space."))
    ]
}
