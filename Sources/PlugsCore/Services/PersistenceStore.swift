import Foundation

/// AI classification provider options configurable in Settings.
public enum AIProviderType: String, CaseIterable, Codable, Identifiable, Sendable {
    case gemini = "Google Gemini"
    case openAICompatible = "OpenAI / Compatible (or Ollama)"
    case onlineOnly = "Online Web Lookup Only (No API Key)"

    public var id: String { rawValue }
}

/// Persistent user configuration for Plugs.
public struct PlugsSettings: Codable, Equatable, Sendable {
    public var scanConfig: ScanConfiguration
    public var aiProvider: AIProviderType
    public var geminiAPIKey: String
    public var geminiModel: String
    public var openAIBaseURL: String
    public var openAIAPIKey: String
    public var openAIModel: String
    public var autoOnlineLookupForUncategorized: Bool

    public init(
        scanConfig: ScanConfiguration = ScanConfiguration(),
        aiProvider: AIProviderType = .gemini,
        geminiAPIKey: String = "",
        geminiModel: String = "gemini-helium",
        openAIBaseURL: String = "https://api.openai.com/v1",
        openAIAPIKey: String = "",
        openAIModel: String = "gpt-4o-mini",
        autoOnlineLookupForUncategorized: Bool = true
    ) {
        self.scanConfig = scanConfig
        self.aiProvider = aiProvider
        self.geminiAPIKey = geminiAPIKey
        self.geminiModel = geminiModel
        self.openAIBaseURL = openAIBaseURL
        self.openAIAPIKey = openAIAPIKey
        self.openAIModel = openAIModel
        self.autoOnlineLookupForUncategorized = autoOnlineLookupForUncategorized
    }
}

/// Cached online/AI classification result stored on disk so repeat scans are instant.
public struct CachedClassification: Codable, Hashable, Sendable {
    public let functionType: PluginFunctionType
    public let source: ClassificationSource
    public let summary: String?
    public let cachedAt: Date

    public init(
        functionType: PluginFunctionType,
        source: ClassificationSource,
        summary: String?,
        cachedAt: Date = Date()
    ) {
        self.functionType = functionType
        self.source = source
        self.summary = summary
        self.cachedAt = cachedAt
    }
}

/// Saves and loads settings, manual tag overrides, and AI/online classification cache under `~/Library/Application Support/Plugs`.
public final class PersistenceStore: @unchecked Sendable {
    public static let shared = PersistenceStore()

    private let baseDirectory: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(baseDirectory: URL? = nil) {
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            self.baseDirectory = appSupport.appendingPathComponent("Plugs", isDirectory: true)
        }

        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601

        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
    }

    private var settingsURL: URL { baseDirectory.appendingPathComponent("settings.json") }
    private var overridesURL: URL { baseDirectory.appendingPathComponent("manual-overrides.json") }
    private var aiCacheURL: URL { baseDirectory.appendingPathComponent("classification-cache.json") }

    public func loadSettings() -> PlugsSettings {
        guard let data = try? Data(contentsOf: settingsURL),
              let decoded = try? decoder.decode(PlugsSettings.self, from: data)
        else {
            return PlugsSettings()
        }
        return decoded
    }

    public func saveSettings(_ settings: PlugsSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        try? data.write(to: settingsURL, options: .atomic)
    }

    public func loadManualOverrides() -> [String: PluginFunctionType] {
        guard let data = try? Data(contentsOf: overridesURL),
              let decoded = try? decoder.decode([String: PluginFunctionType].self, from: data)
        else {
            return [:]
        }
        return decoded
    }

    public func saveManualOverrides(_ overrides: [String: PluginFunctionType]) {
        guard let data = try? encoder.encode(overrides) else { return }
        try? data.write(to: overridesURL, options: .atomic)
    }

    public func loadClassificationCache() -> [String: CachedClassification] {
        guard let data = try? Data(contentsOf: aiCacheURL),
              let decoded = try? decoder.decode([String: CachedClassification].self, from: data)
        else {
            return [:]
        }
        return decoded
    }

    public func saveClassificationCache(_ cache: [String: CachedClassification]) {
        guard let data = try? encoder.encode(cache) else { return }
        try? data.write(to: aiCacheURL, options: .atomic)
    }
}
