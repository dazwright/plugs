import AppKit
import SwiftUI
#if canImport(PlugsCore)
import PlugsCore
#endif

@main
public struct PlugsApp: App {
    @StateObject private var viewModel = PlugsViewModel()

    public init() {}

    public var body: some Scene {
        WindowGroup("Plugs") {
            ContentView(viewModel: viewModel)
                .frame(minWidth: 1020, minHeight: 640)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 800)
        .commands {
            CommandMenu("Library") {
                Button("Rescan All Libraries & Drives") {
                    Task { await viewModel.scanAll() }
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("Check All for Updates") {
                    Task { await viewModel.checkAllUpdates() }
                }
                .keyboardShortcut("u", modifiers: [.command, .shift])

                Button("Auto-Identify Uncategorized Plugins") {
                    Task { await viewModel.classifyUncategorizedOnlineOrAI() }
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])

                Divider()

                Button("Grid View") {
                    viewModel.viewMode = .grid
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("List View") {
                    viewModel.viewMode = .list
                }
                .keyboardShortcut("2", modifiers: .command)

                Divider()

                Button("Choose External Drive…") {
                    viewModel.chooseExternalDriveFolderViaPanel()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
