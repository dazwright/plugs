import SwiftUI

public struct ContentView: View {
    @ObservedObject var viewModel: PlugsViewModel

    public init(viewModel: PlugsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                // Left fixed studio sidebar
                SidebarView(viewModel: viewModel)
                    .frame(width: 238)

                Rectangle()
                    .fill(PlugsTheme.borderHairline)
                    .frame(width: 1)

                // Right workspace: Top Search/Utility Bar + Grid/List Canvas + Inspector
                VStack(spacing: 0) {
                    topUtilityBar

                    Rectangle()
                        .fill(PlugsTheme.borderHairline)
                        .frame(height: 1)

                    HStack(spacing: 0) {
                        PluginListView(viewModel: viewModel)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if let plugin = viewModel.selectedPlugin {
                            Rectangle()
                                .fill(PlugsTheme.borderHairline)
                                .frame(width: 1)

                            PluginDetailView(viewModel: viewModel, plugin: plugin) {
                                viewModel.selectedPluginID = nil
                            }
                            .frame(width: 368)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                    .animation(.easeOut(duration: 0.16), value: viewModel.selectedPluginID != nil)
                }
            }

            statusFooterBar
        }
        .background(PlugsTheme.canvasBg)
        .preferredColorScheme(.dark)
        .task {
            if viewModel.plugins.isEmpty {
                await viewModel.scanAll()
            }
        }
        .sheet(item: $viewModel.activeUninstallPlan) { _ in
            if let binding = Binding($viewModel.activeUninstallPlan) {
                UninstallSheetView(viewModel: viewModel, plan: binding)
            }
        }
        .alert("Removal Complete", isPresented: $viewModel.showUninstallResultAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            if let result = viewModel.lastUninstallResult {
                if result.failedItems.isEmpty {
                    Text("Moved \(result.succeededCount) item\(result.succeededCount == 1 ? "" : "s") safely to the Trash.")
                } else {
                    let failureSummary = result.failedItems
                        .prefix(3)
                        .map { "\($0.path): \($0.reason)" }
                        .joined(separator: "\n")
                    Text("Moved \(result.succeededCount) item(s) to Trash, but \(result.failedCount) could not be removed:\n\(failureSummary)")
                }
            }
        }
    }

    // MARK: - Top Search & Hardware Action Bar

    private var topUtilityBar: some View {
        HStack(spacing: 12) {
            // Recessed dark search well with inline scope selector (PlugHub style)
            HStack(spacing: 0) {
                Menu {
                    ForEach(PluginSearchScope.allCases) { scope in
                        Button {
                            viewModel.searchScope = scope
                        } label: {
                            HStack {
                                Text(scope.rawValue)
                                if viewModel.searchScope == scope {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(viewModel.searchScope.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(PlugsTheme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(PlugsTheme.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Rectangle()
                    .fill(PlugsTheme.borderHairline)
                    .frame(width: 1, height: 18)

                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(PlugsTheme.textMuted)

                    TextField("Search plugins, developers, paths…", text: $viewModel.searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(PlugsTheme.textPrimary)

                    if !viewModel.searchText.isEmpty {
                        Button {
                            viewModel.searchText = ""
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(PlugsTheme.accentBlue)
                        }
                        .buttonStyle(.plain)
                        .help("Clear Search")
                    }
                }
                .padding(.horizontal, 10)
            }
            .frame(maxWidth: 460, minHeight: 32, maxHeight: 32)
            .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(PlugsTheme.borderHairline, lineWidth: 1)
            )

            Spacer()

            // Tactile monochrome hardware buttons (no AI sparkles)
            HStack(spacing: 8) {
                if viewModel.uncategorizedCount > 0 {
                    Button {
                        Task { await viewModel.classifyUncategorizedOnlineOrAI() }
                    } label: {
                        HStack(spacing: 5) {
                            if viewModel.isRunningAIClassification {
                                ProgressView()
                                    .controlSize(.mini)
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: "tag")
                                    .font(.system(size: 11))
                            }
                            Text("Identify (\(viewModel.uncategorizedCount))")
                        }
                    }
                    .buttonStyle(HardwareButtonStyle())
                    .disabled(viewModel.isRunningAIClassification)
                    .help("Auto-identify function categories for uncategorized plugins (⇧⌘I)")
                }

                Button {
                    Task { await viewModel.scanAll() }
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isScanning {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.7)
                        }
                        Text("Rescan")
                    }
                }
                .buttonStyle(HardwareButtonStyle())
                .disabled(viewModel.isScanning)
                .help("Rescan Main Library, User Library, Applications, and External Drive (⌘R)")

                Button {
                    Task { await viewModel.checkAllUpdates() }
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isCheckingUpdates {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.7)
                        }
                        Text("Check Updates")
                    }
                }
                .buttonStyle(HardwareButtonStyle())
                .disabled(viewModel.isCheckingUpdates || viewModel.plugins.isEmpty)
                .help("Check Sparkle feeds, public releases, and Hub Apps (⇧⌘U)")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(PlugsTheme.toolbarBg)
    }

    // MARK: - Compact Hardware Status Bar

    private var statusFooterBar: some View {
        HStack(spacing: 10) {
            if viewModel.isScanning || viewModel.isCheckingUpdates || viewModel.isRunningAIClassification {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.75)
            } else {
                StudioLED(color: PlugsTheme.ledGreen, isLit: true, size: 6)
            }

            Text(footerStatusText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(PlugsTheme.textSecondary)
                .lineLimit(1)

            Spacer()

            if let driveName = viewModel.settings.scanConfig.externalDriveName {
                HStack(spacing: 5) {
                    StudioLED(
                        color: viewModel.externalDriveConnected ? PlugsTheme.ledGreen : PlugsTheme.ledAmber,
                        isLit: true,
                        size: 5.5
                    )
                    Text(driveName)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(viewModel.externalDriveConnected ? PlugsTheme.textPrimary : PlugsTheme.ledAmber)
                }
            }

            Text("\(viewModel.plugins.count) PLUGINS  •  \(viewModel.plugins.reduce(0) { $0 + $1.installations.count }) FILES")
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(PlugsTheme.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(PlugsTheme.inspectorBg)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(PlugsTheme.borderHairline)
                .frame(height: 1)
        }
    }

    private var footerStatusText: String {
        if viewModel.isScanning {
            return viewModel.scanStage.isEmpty ? "Scanning audio libraries…" : viewModel.scanStage
        }
        if let banner = viewModel.statusBanner, !banner.isEmpty {
            return banner
        }
        return "Ready"
    }
}
