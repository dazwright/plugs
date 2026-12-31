import Foundation

/// Checks for available plugin updates using:
/// 1. Embedded Sparkle `SUFeedURL` appcasts in plugin/standalone bundles
/// 2. Public GitHub Releases feeds for open-source plugins
/// 3. Manufacturer Hub App detection (Native Access, BLEASS Manager, Klevgrand, Arturia Software Center, etc.)
/// 4. Direct manufacturer downloads/updates website links
public actor UpdateChecker {
    private let registry: ManufacturerRegistry

    public init(registry: ManufacturerRegistry = .shared) {
        self.registry = registry
    }

    public func checkUpdate(for plugin: AudioPlugin) async -> UpdateStatus {
        let installed = plugin.installedVersion

        // 1. Live Sparkle Appcast check if the bundle advertises SUFeedURL
        if let feedURLString = plugin.sparkleFeedURL,
           let feedURL = URL(string: feedURLString) {
            if let sparkleItem = await fetchLatestSparkleRelease(from: feedURL) {
                if let latest = sparkleItem.shortVersion ?? sparkleItem.version {
                    if installed != "Unknown" && SemanticVersion.compare(installed, latest) == .orderedAscending {
                        return .updateAvailable(
                            latestVersion: latest,
                            downloadURL: sparkleItem.downloadURL ?? plugin.manufacturerInfo?.updatesURL,
                            releaseNotes: sparkleItem.releaseNotesURL
                        )
                    } else if installed != "Unknown" {
                        return .upToDate(latestVersion: latest)
                    }
                }
            }
        }

        // 2. Public GitHub Releases check for known GitHub-hosted audio plugins
        if let manufacturer = plugin.manufacturerInfo,
           let repo = matchingGitHubRepo(pluginName: plugin.name, map: manufacturer.githubRepoMap) {
            if let release = await fetchLatestGitHubRelease(repo: repo) {
                let latest = release.tagVersion
                if installed != "Unknown" && SemanticVersion.compare(installed, latest) == .orderedAscending {
                    return .updateAvailable(
                        latestVersion: latest,
                        downloadURL: release.htmlURL,
                        releaseNotes: release.htmlURL
                    )
                } else if installed != "Unknown" {
                    return .upToDate(latestVersion: latest)
                }
            }
        }

        // 3. Dedicated Manufacturer Hub App (e.g. Native Access, BLEASS Manager, Klevgrand, Waves Central, etc.)
        if let manufacturer = plugin.manufacturerInfo, let hub = manufacturer.hubApp {
            let installedPath = registry.installedHubAppPath(for: hub)
            return .managedByHub(
                hubName: hub.name,
                isInstalled: installedPath != nil,
                appPath: installedPath,
                fallbackURL: manufacturer.updatesURL
            )
        }

        // 4. Manufacturer direct updates website
        if let manufacturer = plugin.manufacturerInfo {
            return .manualCheck(websiteURL: manufacturer.updatesURL)
        }

        // 5. Fallback web search URL for unrecognized manufacturers
        let query = "\(plugin.manufacturer) \(plugin.name) plugin download update"
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return .manualCheck(websiteURL: "https://duckduckgo.com/?q=\(query)")
    }

    // MARK: - Sparkle XML Appcast

    public struct SparkleReleaseItem: Sendable {
        public let shortVersion: String?
        public let version: String?
        public let downloadURL: String?
        public let releaseNotesURL: String?
    }

    private func fetchLatestSparkleRelease(from url: URL) async -> SparkleReleaseItem? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("Plugs-macOS/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode)
        else {
            return nil
        }

        return Self.parseSparkleAppcast(data: data)
    }

    public static func parseSparkleAppcast(data: Data) -> SparkleReleaseItem? {
        let delegate = SparkleXMLDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()

        return delegate.items.max { lhs, rhs in
            let lv = lhs.shortVersion ?? lhs.version ?? ""
            let rv = rhs.shortVersion ?? rhs.version ?? ""
            return SemanticVersion.compare(lv, rv) == .orderedAscending
        }
    }

    // MARK: - GitHub Releases API

    private struct GitHubReleaseInfo: Sendable {
        let tagVersion: String
        let htmlURL: String
    }

    private func matchingGitHubRepo(pluginName: String, map: [String: String]) -> String? {
        guard !map.isEmpty else { return nil }
        let lower = pluginName.lowercased()
        for (key, repo) in map {
            if lower.contains(key.lowercased()) {
                return repo
            }
        }
        return nil
    }

    private func fetchLatestGitHubRelease(repo: String) async -> GitHubReleaseInfo? {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Plugs-macOS/1.0", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String
        else {
            return nil
        }

        let cleanedTag = tag
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"^[vV]\.?"#, with: "", options: .regularExpression)
        let htmlURL = (json["html_url"] as? String) ?? "https://github.com/\(repo)/releases"

        return GitHubReleaseInfo(tagVersion: cleanedTag, htmlURL: htmlURL)
    }
}

/// Lightweight XMLParser delegate for Sparkle appcast feeds.
private final class SparkleXMLDelegate: NSObject, XMLParserDelegate {
    var items: [UpdateChecker.SparkleReleaseItem] = []

    private var insideItem = false
    private var currentElement = ""
    private var currentText = ""

    private var itemShortVersion: String?
    private var itemVersion: String?
    private var itemDownloadURL: String?
    private var itemReleaseNotesURL: String?

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName.lowercased()
        currentText = ""

        if currentElement == "item" {
            insideItem = true
            itemShortVersion = nil
            itemVersion = nil
            itemDownloadURL = nil
            itemReleaseNotesURL = nil
        } else if insideItem && currentElement == "enclosure" {
            if let sv = attributeDict["sparkle:shortVersionString"], !sv.isEmpty {
                itemShortVersion = sv
            }
            if let v = attributeDict["sparkle:version"], !v.isEmpty {
                itemVersion = v
            }
            if let url = attributeDict["url"], !url.isEmpty {
                itemDownloadURL = url
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let lower = elementName.lowercased()
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        if insideItem {
            switch lower {
            case "sparkle:shortversionstring":
                if !trimmed.isEmpty { itemShortVersion = trimmed }
            case "sparkle:version":
                if !trimmed.isEmpty { itemVersion = trimmed }
            case "sparkle:releasenoteslink":
                if !trimmed.isEmpty { itemReleaseNotesURL = trimmed }
            case "link":
                if itemDownloadURL == nil && !trimmed.isEmpty { itemDownloadURL = trimmed }
            case "item":
                if itemShortVersion != nil || itemVersion != nil {
                    items.append(
                        UpdateChecker.SparkleReleaseItem(
                            shortVersion: itemShortVersion,
                            version: itemVersion,
                            downloadURL: itemDownloadURL,
                            releaseNotesURL: itemReleaseNotesURL
                        )
                    )
                }
                insideItem = false
            default:
                break
            }
        }

        currentElement = ""
        currentText = ""
    }
}
