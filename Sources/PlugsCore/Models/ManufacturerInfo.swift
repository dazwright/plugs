import Foundation

/// Information about a manufacturer's dedicated update/license hub app (e.g. Native Access, BLEASS, Klevgrand).
public struct HubAppInfo: Codable, Hashable, Sendable {
    public let name: String
    public let bundleIdentifiers: [String]
    public let candidateAppPaths: [String]
    public let downloadURL: String
    public let urlScheme: String?

    public init(
        name: String,
        bundleIdentifiers: [String],
        candidateAppPaths: [String],
        downloadURL: String,
        urlScheme: String? = nil
    ) {
        self.name = name
        self.bundleIdentifiers = bundleIdentifiers
        self.candidateAppPaths = candidateAppPaths
        self.downloadURL = downloadURL
        self.urlScheme = urlScheme
    }
}

/// Directory entry for an audio plugin manufacturer.
public struct ManufacturerInfo: Codable, Hashable, Sendable {
    public let canonicalName: String
    public let aliases: [String]
    public let bundleIDPrefixes: [String]
    public let websiteURL: String
    public let updatesURL: String
    public let hubApp: HubAppInfo?
    public let githubRepoMap: [String: String]

    public init(
        canonicalName: String,
        aliases: [String] = [],
        bundleIDPrefixes: [String] = [],
        websiteURL: String,
        updatesURL: String,
        hubApp: HubAppInfo? = nil,
        githubRepoMap: [String: String] = [:]
    ) {
        self.canonicalName = canonicalName
        self.aliases = aliases
        self.bundleIDPrefixes = bundleIDPrefixes
        self.websiteURL = websiteURL
        self.updatesURL = updatesURL
        self.hubApp = hubApp
        self.githubRepoMap = githubRepoMap
    }
}
