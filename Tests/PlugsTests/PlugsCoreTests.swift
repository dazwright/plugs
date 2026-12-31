import Foundation
import XCTest
#if canImport(PlugsCore)
import PlugsCore
#else
@testable import Plugs
#endif

final class PlugsCoreTests: XCTestCase {
    func testSemanticVersionComparison() {
        XCTAssertEqual(SemanticVersion.compare("1.2.3", "1.2.4"), .orderedAscending)
        XCTAssertEqual(SemanticVersion.compare("v2.0", "1.9.9"), .orderedDescending)
        XCTAssertEqual(SemanticVersion.compare("3.1.0", "3.1"), .orderedSame)
        XCTAssertEqual(SemanticVersion.compare("1.10.0", "1.2.0"), .orderedDescending)
        XCTAssertEqual(SemanticVersion.compare("2.4.1 (Build 102)", "2.5.0"), .orderedAscending)
    }

    func testManufacturerHubResolution() {
        let registry = ManufacturerRegistry.shared

        let bleass = registry.resolveManufacturer(
            hint: nil,
            bundleIdentifier: "com.bleass.delay",
            pluginName: "BLEASS Delay"
        )
        XCTAssertEqual(bleass?.canonicalName, "BLEASS")
        XCTAssertEqual(bleass?.hubApp?.name, "BLEASS Manager")

        let ni = registry.resolveManufacturer(
            hint: "Native Instruments",
            bundleIdentifier: "com.native-instruments.MassiveX",
            pluginName: "Massive X"
        )
        XCTAssertEqual(ni?.canonicalName, "Native Instruments")
        XCTAssertEqual(ni?.hubApp?.name, "Native Access")

        let klevgrand = registry.resolveManufacturer(
            hint: nil,
            bundleIdentifier: "se.klevgrand.korvpressor",
            pluginName: "Korvpressor"
        )
        XCTAssertEqual(klevgrand?.canonicalName, "Klevgrand")
        XCTAssertEqual(klevgrand?.hubApp?.name, "Klevgrand")
    }

    func testLocalFunctionClassification() {
        let classifier = FunctionClassifier.shared

        let delay = classifier.classifyLocally(name: "BLEASS Delay", manufacturer: "BLEASS", installations: [])
        XCTAssertEqual(delay.functionType, .delay)

        let filter = classifier.classifyLocally(name: "BLEASS Filter", manufacturer: "BLEASS", installations: [])
        XCTAssertEqual(filter.functionType, .filter)

        let sequencer = classifier.classifyLocally(name: "BLEASS Sequencer", manufacturer: "BLEASS", installations: [])
        XCTAssertEqual(sequencer.functionType, .sequencer)

        let vst3Install = PluginInstallation(
            format: .vst3,
            path: "/Library/Audio/Plug-Ins/VST3/MysteryFX.vst3",
            fileName: "MysteryFX.vst3",
            scope: .mainLibrary,
            bundleIdentifier: "com.example.mystery",
            version: "1.0.0",
            buildVersion: "1",
            installedDate: nil,
            lastUpdatedDate: nil,
            sizeBytes: 1024,
            architecture: .universal,
            rawVST3Subcategories: ["Fx", "Reverb"]
        )
        let fromVST3 = classifier.classifyLocally(name: "MysteryFX", manufacturer: "Example", installations: [vst3Install])
        XCTAssertEqual(fromVST3.functionType, .reverb)
        XCTAssertEqual(fromVST3.source, .metadata)
    }

    func testAIJSONResponseParsing() {
        let classifier = FunctionClassifier.shared
        let raw = """
        ```json
        {"functionType": "Delay", "summary": "A stereo ping-pong tape delay plugin."}
        ```
        """
        let parsed = classifier.parseAIJSONResponse(raw)
        XCTAssertEqual(parsed?.functionType, .delay)
        XCTAssertEqual(parsed?.source, .ai)
        XCTAssertEqual(parsed?.summary, "A stereo ping-pong tape delay plugin.")
    }

    func testSparkleAppcastParsing() {
        let xml = """
        <?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
          <channel>
            <item>
              <title>Version 2.1.0</title>
              <sparkle:releaseNotesLink>https://example.com/notes-2.1.html</sparkle:releaseNotesLink>
              <enclosure url="https://example.com/plugin-2.1.0.dmg" sparkle:shortVersionString="2.1.0" sparkle:version="210" />
            </item>
            <item>
              <title>Version 2.3.4</title>
              <sparkle:releaseNotesLink>https://example.com/notes-2.3.html</sparkle:releaseNotesLink>
              <enclosure url="https://example.com/plugin-2.3.4.dmg" sparkle:shortVersionString="2.3.4" sparkle:version="234" />
            </item>
          </channel>
        </rss>
        """
        let item = UpdateChecker.parseSparkleAppcast(data: Data(xml.utf8))
        XCTAssertEqual(item?.shortVersion, "2.3.4")
        XCTAssertEqual(item?.downloadURL, "https://example.com/plugin-2.3.4.dmg")
        XCTAssertEqual(item?.releaseNotesURL, "https://example.com/notes-2.3.html")
    }
}
