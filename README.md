# Plugs — macOS Audio Plugin Manager

**Plugs** is an open-source, native macOS SwiftUI app for discovering, organizing, classifying, updating, and completely removing audio plugins on your Mac and an external drive.

## Features

- **Full Drive & Library Scanning**
  - Main Library (`/Library/Audio/Plug-Ins/{Components,VST3,VST,CLAP}` & Avid AAX)
  - User Profile Library (`~/Library/Audio/Plug-Ins/...`)
  - Standalone Audio Apps (`/Applications` & `~/Applications`)
  - **External Drive Support** — pick any mounted external volume (or folder on it) from the Sidebar or Settings to scan VST, VST3, AU, and Standalone plugins stored off-disk.
- **Organize & Sort Your Way**
  - Group by **File Type** (`AU`, `VST3`, `VST`, `Standalone`, `CLAP`, `AAX`), **Function Type** (`Delay`, `Filter`, `Sequencer / Arp`, `Reverb`, `Synthesizer`, `EQ`, `Compressor / Dynamics`, etc.), or **Manufacturer**.
  - Sort by Name, Manufacturer, Function Type, File Type, Installed Date, Last Updated Date, Update Status, or Disk Size.
  - Instant search across plugin name, vendor, function, format, bundle ID, and file paths.
- **Smart Function Classification (Metadata + Online / AI)**
  - Reads VST3 `moduleinfo.json` subcategories and Audio Unit `AudioComponents` metadata.
  - Built-in catalog & keyword rules covering BLEASS, Native Instruments, Klevgrand, FabFilter, Valhalla, Soundtoys, Arturia, Xfer, and more.
  - **Online & AI Lookup**: Works out-of-the-box with no-key online web lookup, or plug in a **Google Gemini API key** (`gemini-helium`, `gemini-3.5-flash-lite`, `gemini-4-neon`) or any **OpenAI-compatible / local Ollama** endpoint in **Settings → AI & Online Lookup**.
  - Manual override dropdown on every plugin, persisted locally.
- **Updates & Manufacturer Hub Apps**
  - Shows exact file path(s), installed date, last updated date, installed version, and CPU architecture (`Universal`, `arm64`, `x86_64`).
  - Live checks embedded **Sparkle** update feeds (`SUFeedURL`) and **GitHub Releases** where available.
  - Built-in Hub App directory for **BLEASS Manager**, **Native Access** (Native Instruments), **Klevgrand**, Arturia Software Center, Waves Central, iZotope Product Portal, PA Installation Manager, UA Connect, Softube Central, Spitfire Audio, XLN Online Installer, and 30+ more — detects installed Hub Apps and launches them directly or links straight to the vendor's downloads page.
- **Safe Deep Uninstaller**
  - Previews every format installed across Main Library, User Library, Applications, and your External Drive (`.vst`, `.vst3`, `.component`, `.app`, `.clap`, `.aaxplugin`) alongside plugin-specific Preferences, Application Support, Caches, and Presets (presets unchecked by default to protect custom patches).
  - Moves selected files safely to macOS **Trash** (prompting once for your Mac administrator password only if root-owned `/Library` or `/Applications` items are included).

---

## Building a macOS `.pkg` Installer

Requires macOS 14 (Sonoma) or later with Xcode or Xcode Command Line Tools (`xcode-select --install`).

### 1. Build `Plugs.pkg` (Recommended)

```bash
chmod +x scripts/build-app.sh scripts/build-pkg.sh
./scripts/build-pkg.sh
```

For a **Universal binary** (`arm64` Apple Silicon + `x86_64` Intel):

```bash
./scripts/build-pkg.sh --universal
```

Optional code signing with Apple Developer certificates:

```bash
./scripts/build-pkg.sh --universal \
  --sign-app "Developer ID Application: Your Name (TEAMID)" \
  --sign-installer "Developer ID Installer: Your Name (TEAMID)"
```

This outputs:
- `dist/Plugs-1.0.0.pkg`
- `dist/Plugs.pkg`

Install by double-clicking `dist/Plugs.pkg` (or via Terminal: `sudo installer -pkg dist/Plugs.pkg -target /`).

### 2. Build a Drag-to-Applications `.dmg`

```bash
chmod +x scripts/build-dmg.sh
./scripts/build-dmg.sh
```

### 3. Open in Xcode or Run Tests

- Open **`Plugs.xcodeproj`** (or **`Package.swift`**) in Xcode and press **⌘R**.
- Run unit tests with:
  ```bash
  swift test
  ```

### 4. Automated GitHub Actions Builds

Every push to `main` automatically runs `swift test`, compiles a Universal macOS `.pkg` and `.dmg`, and uploads them as workflow artifacts. Pushing a version tag (e.g. `git tag v1.0.0 && git push origin v1.0.0`) automatically publishes a GitHub Release with `Plugs-1.0.0.pkg` and `Plugs.dmg` attached.

---

## First-Launch Notes on macOS

- **Unsigned Local Builds**: If you build without an Apple Developer certificate, right-click `Plugs.pkg` → **Open** (or allow in **System Settings → Privacy & Security**) to run the installer.
- **External Drive Access**: Select your external drive in the Sidebar (`External Drive → ...`) or **Settings (⌘,) → Drives & Libraries**.
- **Removing `/Library` Plugins**: Moving system-wide plugins from `/Library/Audio/Plug-Ins` to Trash triggers a single standard macOS administrator password prompt.

## License

MIT — see [LICENSE](LICENSE).
