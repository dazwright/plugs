import AppKit
import SwiftUI

public struct SettingsView: View {
    @ObservedObject var viewModel: PlugsViewModel

    public init(viewModel: PlugsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Subtle studio header with UK plug logo
            HStack(spacing: 10) {
                UKPlugLogoView(size: 26, showLED: true)
                VStack(alignment: .leading, spacing: 1) {
                    Text("PLUGS SETTINGS")
                        .font(.system(size: 13, weight: .heavy))
                        .tracking(1.0)
                        .foregroundStyle(PlugsTheme.textPrimary)
                    Text("Audio Plugin Utility • v1.0.0")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(PlugsTheme.textMuted)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(PlugsTheme.sidebarBg)

            Rectangle()
                .fill(PlugsTheme.borderHairline)
                .frame(height: 1)

            TabView {
                scanLocationsTab
                    .tabItem {
                        Label("Drives & Libraries", systemImage: "externaldrive")
                    }

                metadataLookupTab
                    .tabItem {
                        Label("Metadata & Lookup", systemImage: "tag")
                    }

                hubAppsTab
                    .tabItem {
                        Label("Vendor Hubs", systemImage: "app.badge.checkmark")
                    }
            }
            .padding(16)
        }
        .frame(width: 600, height: 470)
        .background(PlugsTheme.canvasBg)
        .preferredColorScheme(.dark)
    }

    // MARK: - Tab 1: Drives & Libraries

    private var scanLocationsTab: some View {
        Form {
            Section("macOS Plugin Libraries") {
                Toggle("Main Library (/Library/Audio/Plug-Ins)", isOn: $viewModel.settings.scanConfig.scanMainLibrary)
                Toggle("User Profile Library (~/Library/Audio/Plug-Ins)", isOn: $viewModel.settings.scanConfig.scanUserLibrary)
                Toggle("Standalone Audio Apps (/Applications & ~/Applications)", isOn: $viewModel.settings.scanConfig.scanApplicationsForStandalones)
                Toggle("Also scan CLAP and AAX formats", isOn: $viewModel.settings.scanConfig.includeAAXAndCLAP)
            }

            Section("External Drive") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.settings.scanConfig.externalDriveName ?? "No External Drive Selected")
                            .font(.headline)
                        Text(viewModel.settings.scanConfig.externalDrivePath ?? "Pick a mounted external drive or folder to scan alongside your Mac.")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Browse…") {
                        viewModel.chooseExternalDriveFolderViaPanel()
                    }
                    .buttonStyle(HardwareButtonStyle())

                    if viewModel.settings.scanConfig.externalDrivePath != nil {
                        Button("Clear") {
                            viewModel.selectExternalDrive(nil)
                        }
                        .buttonStyle(HardwareButtonStyle(variant: .danger))
                    }
                }

                if !viewModel.mountedVolumes.isEmpty {
                    Picker("Quick Select Mounted Drive", selection: Binding(
                        get: { viewModel.settings.scanConfig.externalDrivePath ?? "" },
                        set: { newPath in
                            let match = viewModel.mountedVolumes.first { $0.path == newPath }
                            viewModel.selectExternalDrive(match)
                        }
                    )) {
                        Text("None").tag("")
                        ForEach(viewModel.mountedVolumes) { vol in
                            Text(vol.name).tag(vol.path)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: viewModel.settings.scanConfig) { _, _ in
            viewModel.saveSettings()
        }
    }

    // MARK: - Tab 2: Metadata & Lookup

    private var metadataLookupTab: some View {
        Form {
            Section("Automatic Categorization") {
                Picker("Lookup Provider", selection: $viewModel.settings.aiProvider) {
                    ForEach(AIProviderType.allCases) { provider in
                        Text(provider.rawValue).tag(provider)
                    }
                }

                Toggle(
                    "Automatically look up unrecognized plugins after scanning",
                    isOn: $viewModel.settings.autoOnlineLookupForUncategorized
                )
            }

            if viewModel.settings.aiProvider == .gemini {
                Section("Gemini API (Optional)") {
                    SecureField("API Key (leave blank for standard web lookup)", text: $viewModel.settings.geminiAPIKey)
                    Picker("Model", selection: $viewModel.settings.geminiModel) {
                        Text("gemini-helium (Fast & Accurate)").tag("gemini-helium")
                        Text("gemini-3.5-flash-lite (Fastest)").tag("gemini-3.5-flash-lite")
                        Text("gemini-4-neon (Highest Reasoning)").tag("gemini-4-neon")
                    }
                }
            } else if viewModel.settings.aiProvider == .openAICompatible {
                Section("OpenAI-Compatible / Local Ollama Endpoint") {
                    TextField("Base URL (e.g. http://localhost:11434/v1)", text: $viewModel.settings.openAIBaseURL)
                    SecureField("API Key (blank for local Ollama)", text: $viewModel.settings.openAIAPIKey)
                    TextField("Model Name", text: $viewModel.settings.openAIModel)
                }
            } else {
                Section("No-Key Web Metadata Lookup") {
                    Text("Plugs classifies unrecognized plugins using public web metadata queries with no API key required.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Local Cache") {
                HStack {
                    Text("Lookup results are cached locally so repeat scans are instant.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear Cache") {
                        viewModel.clearAICache()
                    }
                    .buttonStyle(HardwareButtonStyle())
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: viewModel.settings) { _, _ in
            viewModel.saveSettings()
        }
    }

    // MARK: - Tab 3: Manufacturer Hub Apps

    private var hubAppsTab: some View {
        let hubVendors = ManufacturerRegistry.shared.manufacturers.filter { $0.hubApp != nil }

        return VStack(alignment: .leading, spacing: 8) {
            Text("Plugs detects installed vendor hub managers so you can launch updates directly.")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(PlugsTheme.textSecondary)

            List(hubVendors, id: \.canonicalName) { vendor in
                if let hub = vendor.hubApp {
                    let installedPath = ManufacturerRegistry.shared.installedHubAppPath(for: hub)
                    HStack {
                        StudioLED(
                            color: installedPath != nil ? PlugsTheme.ledGreen : PlugsTheme.ledOff,
                            isLit: installedPath != nil,
                            size: 7
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(hub.name)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(PlugsTheme.textPrimary)
                            Text(vendor.canonicalName)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(PlugsTheme.textSecondary)
                        }

                        Spacer()

                        Text(installedPath != nil ? "INSTALLED" : "NOT FOUND")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(installedPath != nil ? PlugsTheme.ledGreen : PlugsTheme.textMuted)

                        Button(installedPath != nil ? "Open" : "Download") {
                            ManufacturerRegistry.shared.openHubAppOrWebsite(for: vendor)
                        }
                        .buttonStyle(HardwareButtonStyle())
                    }
                }
            }
            .listStyle(.inset)
        }
    }
}
