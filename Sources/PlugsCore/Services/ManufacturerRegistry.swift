import AppKit
import Foundation

/// Curated directory of audio plugin manufacturers, their update pages,
/// GitHub release repos (for open-source plugins), and dedicated Hub Apps
/// (such as BLEASS, Native Instruments' Native Access, and Klevgrand).
public final class ManufacturerRegistry: Sendable {
    public static let shared = ManufacturerRegistry()

    public let manufacturers: [ManufacturerInfo]

    public init(manufacturers: [ManufacturerInfo] = ManufacturerRegistry.defaultManufacturers) {
        self.manufacturers = manufacturers
    }

    /// Resolves a plugin's manufacturer using bundle identifier prefixes, extracted hints, and plugin name prefixes.
    public func resolveManufacturer(
        hint: String?,
        bundleIdentifier: String?,
        pluginName: String
    ) -> ManufacturerInfo? {
        let lowerBundle = bundleIdentifier?.lowercased() ?? ""
        let lowerHint = hint?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let lowerName = pluginName.lowercased()

        // 1. Exact/prefix match on bundle identifier (highest confidence)
        if !lowerBundle.isEmpty {
            for info in manufacturers {
                for prefix in info.bundleIDPrefixes {
                    if lowerBundle.hasPrefix(prefix.lowercased()) || lowerBundle.contains(prefix.lowercased()) {
                        return info
                    }
                }
            }
        }

        // 2. Match against extracted manufacturer hint
        if !lowerHint.isEmpty {
            for info in manufacturers {
                if info.canonicalName.lowercased() == lowerHint { return info }
                for alias in info.aliases {
                    if lowerHint == alias.lowercased() || lowerHint.contains(alias.lowercased()) {
                        return info
                    }
                }
            }
        }

        // 3. Match against plugin name prefix (e.g. "BLEASS Delay", "ValhallaVintageVerb", "FabFilter Pro-Q 3")
        for info in manufacturers {
            let names = [info.canonicalName] + info.aliases
            for candidate in names where candidate.count >= 4 {
                if lowerName.hasPrefix(candidate.lowercased()) {
                    return info
                }
            }
        }

        return nil
    }

    /// Checks whether a manufacturer's Hub App is installed on this Mac and returns its `.app` path if found.
    public func installedHubAppPath(for hub: HubAppInfo) -> String? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path

        // Check known bundle IDs via LaunchServices
        for bundleID in hub.bundleIdentifiers {
            if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
               fm.fileExists(atPath: appURL.path) {
                return appURL.path
            }
        }

        // Check candidate file paths in /Applications and ~/Applications
        for rawPath in hub.candidateAppPaths {
            let expanded = rawPath.replacingOccurrences(of: "~", with: home)
            if fm.fileExists(atPath: expanded) {
                return expanded
            }
        }

        return nil
    }

    /// Launches a Hub App if installed, or opens its download/account page in the default browser.
    @MainActor
    public func openHubAppOrWebsite(for info: ManufacturerInfo) {
        if let hub = info.hubApp {
            if let installedPath = installedHubAppPath(for: hub) {
                let appURL = URL(fileURLWithPath: installedPath)
                let config = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.openApplication(at: appURL, configuration: config)
                return
            }
            if let scheme = hub.urlScheme, let schemeURL = URL(string: scheme) {
                if NSWorkspace.shared.open(schemeURL) {
                    return
                }
            }
        }
        if let url = URL(string: info.updatesURL) ?? URL(string: info.websiteURL) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Curated Manufacturer Directory

    public static let defaultManufacturers: [ManufacturerInfo] = [
        // --- Highlighted Hub-App Manufacturers ---
        ManufacturerInfo(
            canonicalName: "BLEASS",
            aliases: ["bleass", "bleass sas"],
            bundleIDPrefixes: ["com.bleass."],
            websiteURL: "https://www.bleass.com",
            updatesURL: "https://www.bleass.com/my-account/",
            hubApp: HubAppInfo(
                name: "BLEASS Manager",
                bundleIdentifiers: ["com.bleass.BLEASSManager", "com.bleass.manager", "com.bleass.hub"],
                candidateAppPaths: [
                    "/Applications/BLEASS Manager.app",
                    "/Applications/BLEASS.app",
                    "~/Applications/BLEASS Manager.app"
                ],
                downloadURL: "https://www.bleass.com/my-account/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Native Instruments",
            aliases: ["native instruments", "ni", "native-instruments", "nativeinstruments"],
            bundleIDPrefixes: ["com.native-instruments."],
            websiteURL: "https://www.native-instruments.com",
            updatesURL: "https://www.native-instruments.com/en/specials/native-access-2/",
            hubApp: HubAppInfo(
                name: "Native Access",
                bundleIdentifiers: ["com.native-instruments.Native Access", "com.native-instruments.NativeAccess"],
                candidateAppPaths: [
                    "/Applications/Native Access.app",
                    "~/Applications/Native Access.app"
                ],
                downloadURL: "https://www.native-instruments.com/en/specials/native-access-2/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Klevgrand",
            aliases: ["klevgrand", "klevgränd", "klevgr", "klevgrand produkter"],
            bundleIDPrefixes: ["se.klevgrand.", "com.klevgrand."],
            websiteURL: "https://klevgrand.com",
            updatesURL: "https://klevgrand.com/account",
            hubApp: HubAppInfo(
                name: "Klevgrand",
                bundleIdentifiers: ["se.klevgrand.klevgrand-app", "se.klevgrand.manager", "com.klevgrand.app"],
                candidateAppPaths: [
                    "/Applications/Klevgrand.app",
                    "/Applications/Klevgrand Manager.app",
                    "~/Applications/Klevgrand.app"
                ],
                downloadURL: "https://klevgrand.com/account"
            )
        ),

        // --- Other Major Hub-App Manufacturers ---
        ManufacturerInfo(
            canonicalName: "Arturia",
            aliases: ["arturia"],
            bundleIDPrefixes: ["com.arturia."],
            websiteURL: "https://www.arturia.com",
            updatesURL: "https://www.arturia.com/support/downloads&manuals",
            hubApp: HubAppInfo(
                name: "Arturia Software Center",
                bundleIdentifiers: ["com.arturia.ArturiaSoftwareCenter"],
                candidateAppPaths: ["/Applications/Arturia/Arturia Software Center.app", "/Applications/Arturia Software Center.app"],
                downloadURL: "https://www.arturia.com/technology/asc"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Waves",
            aliases: ["waves", "waves audio"],
            bundleIDPrefixes: ["com.wavesaudio.", "com.waves."],
            websiteURL: "https://www.waves.com",
            updatesURL: "https://www.waves.com/downloads/central",
            hubApp: HubAppInfo(
                name: "Waves Central",
                bundleIdentifiers: ["com.waves.WavesCentral"],
                candidateAppPaths: ["/Applications/Waves Central.app"],
                downloadURL: "https://www.waves.com/downloads/central"
            )
        ),
        ManufacturerInfo(
            canonicalName: "iZotope",
            aliases: ["izotope", "izotope, inc."],
            bundleIDPrefixes: ["com.izotope."],
            websiteURL: "https://www.izotope.com",
            updatesURL: "https://www.izotope.com/en/products/downloads.html",
            hubApp: HubAppInfo(
                name: "iZotope Product Portal",
                bundleIdentifiers: ["com.izotope.productportal"],
                candidateAppPaths: ["/Applications/iZotope Product Portal.app"],
                downloadURL: "https://www.izotope.com/en/products/downloads.html"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Plugin Alliance",
            aliases: ["plugin alliance", "brainworx", "elysia", "lindell", "spl", "unfiltered audio", "bx_"],
            bundleIDPrefixes: ["com.plugin-alliance.", "com.brainworx.", "com.unfilteredaudio."],
            websiteURL: "https://www.plugin-alliance.com",
            updatesURL: "https://www.plugin-alliance.com/en/installation-manager.html",
            hubApp: HubAppInfo(
                name: "PA Installation Manager",
                bundleIdentifiers: ["com.plugin-alliance.InstallationManager"],
                candidateAppPaths: [
                    "/Applications/Plugin Alliance Installation Manager.app",
                    "/Applications/PA Installation Manager.app"
                ],
                downloadURL: "https://www.plugin-alliance.com/en/installation-manager.html"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Universal Audio",
            aliases: ["universal audio", "uad", "uaudio"],
            bundleIDPrefixes: ["com.uaudio."],
            websiteURL: "https://www.uaudio.com",
            updatesURL: "https://www.uaudio.com/uad/downloads/",
            hubApp: HubAppInfo(
                name: "UA Connect",
                bundleIdentifiers: ["com.uaudio.ua-connect", "com.uaudio.UAConnect"],
                candidateAppPaths: ["/Applications/UA Connect.app"],
                downloadURL: "https://www.uaudio.com/downloads/uaconnect"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Softube",
            aliases: ["softube"],
            bundleIDPrefixes: ["com.softube."],
            websiteURL: "https://www.softube.com",
            updatesURL: "https://www.softube.com/softube-central",
            hubApp: HubAppInfo(
                name: "Softube Central",
                bundleIdentifiers: ["com.softube.SoftubeCentral"],
                candidateAppPaths: ["/Applications/Softube Central.app"],
                downloadURL: "https://www.softube.com/softube-central"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Spitfire Audio",
            aliases: ["spitfire", "spitfire audio"],
            bundleIDPrefixes: ["com.spitfireaudio."],
            websiteURL: "https://www.spitfireaudio.com",
            updatesURL: "https://www.spitfireaudio.com/info/library-manager/",
            hubApp: HubAppInfo(
                name: "Spitfire Audio App",
                bundleIdentifiers: ["com.spitfireaudio.spitfireaudio"],
                candidateAppPaths: ["/Applications/Spitfire Audio.app"],
                downloadURL: "https://www.spitfireaudio.com/info/library-manager/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Output",
            aliases: ["output", "output inc"],
            bundleIDPrefixes: ["com.output."],
            websiteURL: "https://output.com",
            updatesURL: "https://output.com/account",
            hubApp: HubAppInfo(
                name: "Output Hub",
                bundleIdentifiers: ["com.output.hub", "com.output.OutputHub"],
                candidateAppPaths: ["/Applications/Output Hub.app"],
                downloadURL: "https://output.com/account"
            )
        ),
        ManufacturerInfo(
            canonicalName: "IK Multimedia",
            aliases: ["ik multimedia", "amplitube", "t-racks", "modo"],
            bundleIDPrefixes: ["com.ikmultimedia."],
            websiteURL: "https://www.ikmultimedia.com",
            updatesURL: "https://www.ikmultimedia.com/products/productmanager/",
            hubApp: HubAppInfo(
                name: "IK Product Manager",
                bundleIdentifiers: ["com.ikmultimedia.ProductManager"],
                candidateAppPaths: ["/Applications/IK Product Manager.app"],
                downloadURL: "https://www.ikmultimedia.com/products/productmanager/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "XLN Audio",
            aliases: ["xln audio", "xln", "addictive drums", "addictive keys", "rc-20", "xo"],
            bundleIDPrefixes: ["com.xlnaudio."],
            websiteURL: "https://www.xlnaudio.com",
            updatesURL: "https://www.xlnaudio.com/install",
            hubApp: HubAppInfo(
                name: "XLN Online Installer",
                bundleIdentifiers: ["com.xlnaudio.onlineinstaller"],
                candidateAppPaths: ["/Applications/XLN Online Installer.app"],
                downloadURL: "https://www.xlnaudio.com/install"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Kilohearts",
            aliases: ["kilohearts", "khs", "phase plant", "snap heap", "multipass"],
            bundleIDPrefixes: ["com.kilohearts."],
            websiteURL: "https://kilohearts.com",
            updatesURL: "https://kilohearts.com/download",
            hubApp: HubAppInfo(
                name: "Kilohearts Installer",
                bundleIdentifiers: ["com.kilohearts.installer"],
                candidateAppPaths: ["/Applications/Kilohearts Installer.app"],
                downloadURL: "https://kilohearts.com/download"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Steinberg",
            aliases: ["steinberg", "halion", "groove agent", "padshop", "retrologue"],
            bundleIDPrefixes: ["com.steinberg."],
            websiteURL: "https://www.steinberg.net",
            updatesURL: "https://o.steinberg.net/en/support/content_and_accessories/steinberg_download_assistant.html",
            hubApp: HubAppInfo(
                name: "Steinberg Download Assistant",
                bundleIdentifiers: ["net.steinberg.SteinbergDownloadAssistant"],
                candidateAppPaths: ["/Applications/Steinberg Download Assistant.app"],
                downloadURL: "https://o.steinberg.net/en/support/content_and_accessories/steinberg_download_assistant.html"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Roland",
            aliases: ["roland", "roland cloud", "zenology"],
            bundleIDPrefixes: ["com.roland.", "jp.co.roland."],
            websiteURL: "https://www.roland.com/cloud/",
            updatesURL: "https://www.roland.com/cloud/roland-cloud-manager",
            hubApp: HubAppInfo(
                name: "Roland Cloud Manager",
                bundleIdentifiers: ["com.rolandcloud.manager"],
                candidateAppPaths: ["/Applications/Roland Cloud Manager.app"],
                downloadURL: "https://www.roland.com/cloud/roland-cloud-manager"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Slate Digital",
            aliases: ["slate digital", "slate"],
            bundleIDPrefixes: ["com.slatedigital."],
            websiteURL: "https://slatedigital.com",
            updatesURL: "https://app.slatedigital.com",
            hubApp: HubAppInfo(
                name: "Slate Digital Connect",
                bundleIdentifiers: ["com.slatedigital.connect"],
                candidateAppPaths: ["/Applications/Slate Digital Connect.app"],
                downloadURL: "https://slatedigital.com/connect/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "MeldaProduction",
            aliases: ["meldaproduction", "melda"],
            bundleIDPrefixes: ["com.meldaproduction."],
            websiteURL: "https://www.meldaproduction.com",
            updatesURL: "https://www.meldaproduction.com/downloads",
            hubApp: HubAppInfo(
                name: "MPluginManager",
                bundleIdentifiers: ["com.meldaproduction.MPluginManager"],
                candidateAppPaths: ["/Applications/MPluginManager.app"],
                downloadURL: "https://www.meldaproduction.com/downloads"
            )
        ),
        ManufacturerInfo(
            canonicalName: "Toontrack",
            aliases: ["toontrack", "ezdrummer", "superior drummer", "ezkeys", "ezbass"],
            bundleIDPrefixes: ["com.toontrack."],
            websiteURL: "https://www.toontrack.com",
            updatesURL: "https://www.toontrack.com/product-manager/",
            hubApp: HubAppInfo(
                name: "Toontrack Product Manager",
                bundleIdentifiers: ["com.toontrack.productmanager"],
                candidateAppPaths: ["/Applications/Toontrack Product Manager.app"],
                downloadURL: "https://www.toontrack.com/product-manager/"
            )
        ),
        ManufacturerInfo(
            canonicalName: "UVI",
            aliases: ["uvi", "uvi workstation", "falcon"],
            bundleIDPrefixes: ["com.uvi."],
            websiteURL: "https://www.uvi.net",
            updatesURL: "https://www.uvi.net/uvi-portal",
            hubApp: HubAppInfo(
                name: "UVI Portal",
                bundleIdentifiers: ["net.uvi.UVIPortal"],
                candidateAppPaths: ["/Applications/UVI Portal.app"],
                downloadURL: "https://www.uvi.net/uvi-portal"
            )
        ),

        // --- Direct Website / Indie Manufacturers ---
        ManufacturerInfo(
            canonicalName: "FabFilter",
            aliases: ["fabfilter"],
            bundleIDPrefixes: ["com.fabfilter."],
            websiteURL: "https://www.fabfilter.com",
            updatesURL: "https://www.fabfilter.com/download"
        ),
        ManufacturerInfo(
            canonicalName: "Valhalla DSP",
            aliases: ["valhalla", "valhalla dsp", "valhalladsp"],
            bundleIDPrefixes: ["com.valhalladsp."],
            websiteURL: "https://valhalladsp.com",
            updatesURL: "https://valhalladsp.com/my-account/"
        ),
        ManufacturerInfo(
            canonicalName: "Soundtoys",
            aliases: ["soundtoys"],
            bundleIDPrefixes: ["com.soundtoys."],
            websiteURL: "https://www.soundtoys.com",
            updatesURL: "https://www.soundtoys.com/my-account/"
        ),
        ManufacturerInfo(
            canonicalName: "u-he",
            aliases: ["u-he", "uhe", "heckmann audio", "diva", "zebra", "repro", "hive"],
            bundleIDPrefixes: ["com.u-he."],
            websiteURL: "https://u-he.com",
            updatesURL: "https://u-he.com/downloads/"
        ),
        ManufacturerInfo(
            canonicalName: "Xfer Records",
            aliases: ["xfer", "xfer records", "serum", "cthulhu", "lfo tool"],
            bundleIDPrefixes: ["com.xferrecords."],
            websiteURL: "https://xferrecords.com",
            updatesURL: "https://xferrecords.com/my_account"
        ),
        ManufacturerInfo(
            canonicalName: "Cableguys",
            aliases: ["cableguys", "shaperbox", "halftime", "kickstart"],
            bundleIDPrefixes: ["de.cableguys.", "com.cableguys."],
            websiteURL: "https://www.cableguys.com",
            updatesURL: "https://www.cableguys.com/login.html"
        ),
        ManufacturerInfo(
            canonicalName: "Baby Audio",
            aliases: ["baby audio", "babyaudio"],
            bundleIDPrefixes: ["com.babyaudio."],
            websiteURL: "https://babyaud.io",
            updatesURL: "https://babyaud.io/downloads"
        ),
        ManufacturerInfo(
            canonicalName: "Minimal Audio",
            aliases: ["minimal audio", "minimalaudio"],
            bundleIDPrefixes: ["com.minimalaudio.", "audio.minimal."],
            websiteURL: "https://www.minimal.audio",
            updatesURL: "https://www.minimal.audio/account"
        ),
        ManufacturerInfo(
            canonicalName: "Goodhertz",
            aliases: ["goodhertz", "ghz"],
            bundleIDPrefixes: ["com.goodhertz."],
            websiteURL: "https://goodhertz.com",
            updatesURL: "https://goodhertz.com/downloads/"
        ),
        ManufacturerInfo(
            canonicalName: "Eventide",
            aliases: ["eventide", "eventide audio"],
            bundleIDPrefixes: ["com.eventide."],
            websiteURL: "https://www.eventideaudio.com",
            updatesURL: "https://www.eventideaudio.com/downloads/"
        ),
        ManufacturerInfo(
            canonicalName: "Tokyo Dawn Labs",
            aliases: ["tokyo dawn", "tdr", "tokyo dawn labs", "tokyo dawn records"],
            bundleIDPrefixes: ["com.tokyodawnlabs.", "com.tdr."],
            websiteURL: "https://www.tokyodawn.net",
            updatesURL: "https://www.tokyodawn.net/tokyo-dawn-labs/"
        ),
        ManufacturerInfo(
            canonicalName: "Audio Damage",
            aliases: ["audio damage", "audiodamage"],
            bundleIDPrefixes: ["com.audiodamage."],
            websiteURL: "https://www.audiodamage.com",
            updatesURL: "https://www.audiodamage.com/pages/my-account"
        ),
        ManufacturerInfo(
            canonicalName: "Sugar Bytes",
            aliases: ["sugar bytes", "sugarbytes"],
            bundleIDPrefixes: ["com.sugar-bytes.", "de.sugar-bytes."],
            websiteURL: "https://sugar-bytes.de",
            updatesURL: "https://sugar-bytes.de/account"
        ),
        ManufacturerInfo(
            canonicalName: "D16 Group",
            aliases: ["d16", "d16 group"],
            bundleIDPrefixes: ["com.d16group."],
            websiteURL: "https://d16.pl",
            updatesURL: "https://d16.pl/userarea"
        ),
        ManufacturerInfo(
            canonicalName: "Sinevibes",
            aliases: ["sinevibes"],
            bundleIDPrefixes: ["com.sinevibes."],
            websiteURL: "https://www.sinevibes.com",
            updatesURL: "https://www.sinevibes.com"
        ),
        ManufacturerInfo(
            canonicalName: "Devious Machines",
            aliases: ["devious machines", "infiltrator", "duck", "pitch monster"],
            bundleIDPrefixes: ["com.deviousmachines."],
            websiteURL: "https://deviousmachines.com",
            updatesURL: "https://deviousmachines.com/my-account/"
        ),
        ManufacturerInfo(
            canonicalName: "Noise Engineering",
            aliases: ["noise engineering"],
            bundleIDPrefixes: ["com.noiseengineering."],
            websiteURL: "https://noiseengineering.us",
            updatesURL: "https://portal.noiseengineering.us"
        ),
        ManufacturerInfo(
            canonicalName: "oeksound",
            aliases: ["oeksound", "soothe", "spiff", "bloom"],
            bundleIDPrefixes: ["com.oeksound."],
            websiteURL: "https://oeksound.com",
            updatesURL: "https://oeksound.com/downloads/"
        ),
        ManufacturerInfo(
            canonicalName: "Cherry Audio",
            aliases: ["cherry audio", "cherryaudio"],
            bundleIDPrefixes: ["com.cherryaudio."],
            websiteURL: "https://cherryaudio.com",
            updatesURL: "https://cherryaudio.com/account"
        ),
        ManufacturerInfo(
            canonicalName: "Vital Audio",
            aliases: ["vital", "vital audio", "matt tytel"],
            bundleIDPrefixes: ["audio.vital."],
            websiteURL: "https://vital.audio",
            updatesURL: "https://account.vital.audio"
        ),
        ManufacturerInfo(
            canonicalName: "Spectrasonics",
            aliases: ["spectrasonics", "omnisphere", "keyscape", "trilian", "stylus rmx"],
            bundleIDPrefixes: ["net.spectrasonics.", "com.spectrasonics."],
            websiteURL: "https://www.spectrasonics.net",
            updatesURL: "https://auth.spectrasonics.net/useracct/"
        ),

        // --- Open-Source / GitHub Release Tracked Manufacturers ---
        ManufacturerInfo(
            canonicalName: "Surge Synth Team",
            aliases: ["surge synth team", "surge xt", "surge", "shortcircuit"],
            bundleIDPrefixes: ["org.surge-synth-team."],
            websiteURL: "https://surge-synthesizer.github.io",
            updatesURL: "https://github.com/surge-synthesizer/surge/releases",
            githubRepoMap: [
                "surge": "surge-synthesizer/surge",
                "surge xt": "surge-synthesizer/surge"
            ]
        ),
        ManufacturerInfo(
            canonicalName: "Chowdhury DSP",
            aliases: ["chowdhury dsp", "chowdsp", "chow tape", "chow matrix", "chow centaur"],
            bundleIDPrefixes: ["com.chowdsp."],
            websiteURL: "https://chowdsp.com",
            updatesURL: "https://chowdsp.com/products.html",
            githubRepoMap: [
                "chowtapemodel": "jatinchowdhury18/AnalogTapeModel",
                "chow tape model": "jatinchowdhury18/AnalogTapeModel",
                "chowmatrix": "Chowdhury-DSP/ChowMatrix",
                "chowcentaur": "jatinchowdhury18/KlonCentaur",
                "byod": "Chowdhury-DSP/BYOD"
            ]
        ),
        ManufacturerInfo(
            canonicalName: "Digital Suburban",
            aliases: ["digital suburban", "dexed"],
            bundleIDPrefixes: ["com.digitalsuburban."],
            websiteURL: "https://asb2m10.github.io/dexed/",
            updatesURL: "https://github.com/asb2m10/dexed/releases",
            githubRepoMap: [
                "dexed": "asb2m10/dexed"
            ]
        ),
        ManufacturerInfo(
            canonicalName: "TheWaveWarden",
            aliases: ["thewavewarden", "odin", "odin2", "odin 2"],
            bundleIDPrefixes: ["com.thewavewarden."],
            websiteURL: "https://thewavewarden.com",
            updatesURL: "https://github.com/TheWaveWarden/odin2/releases",
            githubRepoMap: [
                "odin": "TheWaveWarden/odin2",
                "odin2": "TheWaveWarden/odin2",
                "odin 2": "TheWaveWarden/odin2"
            ]
        ),
        ManufacturerInfo(
            canonicalName: "Michael Willis",
            aliases: ["dragonfly", "dragonfly reverb"],
            bundleIDPrefixes: ["com.michaelwillis."],
            websiteURL: "https://michaelwillis.github.io/dragonfly-reverb/",
            updatesURL: "https://github.com/michaelwillis/dragonfly-reverb/releases",
            githubRepoMap: [
                "dragonfly": "michaelwillis/dragonfly-reverb"
            ]
        ),
        ManufacturerInfo(
            canonicalName: "Airwindows",
            aliases: ["airwindows"],
            bundleIDPrefixes: ["com.airwindows."],
            websiteURL: "https://www.airwindows.com",
            updatesURL: "https://github.com/airwindows/airwindows/releases",
            githubRepoMap: [
                "consolidated": "baconpaul/airwin2rack"
            ]
        )
    ]
}
