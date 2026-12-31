import SwiftUI

public struct PluginListView: View {
    @ObservedObject var viewModel: PlugsViewModel

    private let gridColumns = [
        GridItem(.adaptive(minimum: 205, maximum: 290), spacing: 12)
    ]

    public init(viewModel: PlugsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            viewHeaderBar

            if viewModel.isScanning && viewModel.plugins.isEmpty {
                scanningPlaceholder
            } else if viewModel.filteredPlugins.isEmpty {
                emptyPlaceholder
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(viewModel.groupedSections) { section in
                            VStack(alignment: .leading, spacing: 10) {
                                if viewModel.groupingMode != .none {
                                    groupHeaderStrip(section)
                                }

                                if viewModel.viewMode == .grid {
                                    LazyVGrid(columns: gridColumns, spacing: 12) {
                                        ForEach(section.plugins) { plugin in
                                            PluginRackCard(
                                                plugin: plugin,
                                                isSelected: viewModel.selectedPluginID == plugin.id,
                                                onSelect: {
                                                    viewModel.selectedPluginID = plugin.id
                                                }
                                            )
                                            .contextMenu {
                                                pluginContextMenu(for: plugin)
                                            }
                                        }
                                    }
                                } else {
                                    VStack(spacing: 4) {
                                        ForEach(section.plugins) { plugin in
                                            compactListRow(plugin)
                                                .contextMenu {
                                                    pluginContextMenu(for: plugin)
                                                }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 4)
                    .padding(.bottom, 22)
                }
            }
        }
        .background(PlugsTheme.canvasBg)
    }

    // MARK: - View Header (Title + Count + Group / Sort / Grid-List Toggle)

    private var viewHeaderBar: some View {
        HStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(viewModel.currentViewTitle)
                    .font(.system(size: 20, weight: .heavy, design: .default))
                    .foregroundStyle(PlugsTheme.textPrimary)
                    .lineLimit(1)

                Text("[\(viewModel.filteredPlugins.count)]")
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textMuted)
            }

            Spacer()

            HStack(spacing: 10) {
                // Group dropdown
                HStack(spacing: 6) {
                    Text("Group:")
                        .font(.system(size: 11.5))
                        .foregroundStyle(PlugsTheme.textMuted)

                    Menu {
                        ForEach(PluginGroupingMode.allCases) { mode in
                            Button {
                                viewModel.groupingMode = mode
                            } label: {
                                HStack {
                                    Text(mode.rawValue)
                                    if viewModel.groupingMode == mode {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(shortGroupingLabel(viewModel.groupingMode))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(PlugsTheme.textPrimary)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(PlugsTheme.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                // Sort dropdown
                HStack(spacing: 6) {
                    Text("Sort:")
                        .font(.system(size: 11.5))
                        .foregroundStyle(PlugsTheme.textMuted)

                    Menu {
                        ForEach(PluginSortOrder.allCases) { order in
                            Button {
                                viewModel.sortOrder = order
                            } label: {
                                HStack {
                                    Text(order.rawValue)
                                    if viewModel.sortOrder == order {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(shortSortLabel(viewModel.sortOrder))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(PlugsTheme.textPrimary)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(PlugsTheme.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                // Grid / List segmented hardware toggle
                HStack(spacing: 0) {
                    Button {
                        viewModel.viewMode = .grid
                    } label: {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(viewModel.viewMode == .grid ? .white : PlugsTheme.textSecondary)
                            .frame(width: 28, height: 26)
                            .background(viewModel.viewMode == .grid ? PlugsTheme.accentIndigo : PlugsTheme.wellBg)
                    }
                    .buttonStyle(.plain)
                    .help("Rack Grid View (⌘1)")

                    Rectangle()
                        .fill(PlugsTheme.borderCard)
                        .frame(width: 1, height: 26)

                    Button {
                        viewModel.viewMode = .list
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(viewModel.viewMode == .list ? .white : PlugsTheme.textSecondary)
                            .frame(width: 28, height: 26)
                            .background(viewModel.viewMode == .list ? PlugsTheme.accentIndigo : PlugsTheme.wellBg)
                    }
                    .buttonStyle(.plain)
                    .help("Compact List View (⌘2)")
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
                )
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: - Group Header Strip (PlugHub italic strip)

    private func groupHeaderStrip(_ section: PluginSection) -> some View {
        HStack {
            Text(cleanGroupTitle(section.title))
                .font(.system(size: 12.5, weight: .regular))
                .italic()
                .foregroundStyle(PlugsTheme.textSecondary)

            Spacer()

            Text("\(section.plugins.count)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(PlugsTheme.textMuted)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(PlugsTheme.groupStripBg, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(PlugsTheme.borderHairline, lineWidth: 1)
        )
    }

    // MARK: - Compact List Mode Row

    private func compactListRow(_ plugin: AudioPlugin) -> some View {
        let isSelected = viewModel.selectedPluginID == plugin.id

        return Button {
            viewModel.selectedPluginID = plugin.id
        } label: {
            HStack(spacing: 12) {
                StudioLED(
                    color: ledColor(for: plugin.updateStatus),
                    isLit: ledIsLit(for: plugin.updateStatus),
                    size: 7
                )

                Text(plugin.name.uppercased())
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(isSelected ? .white : PlugsTheme.textPrimary)
                    .lineLimit(1)
                    .frame(minWidth: 150, alignment: .leading)

                Text(plugin.manufacturer)
                    .font(.system(size: 12))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.82) : PlugsTheme.textSecondary)
                    .lineLimit(1)
                    .frame(width: 130, alignment: .leading)

                Text(plugin.functionType.rawValue.uppercased())
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.82) : PlugsTheme.textMuted)
                    .lineLimit(1)
                    .frame(width: 120, alignment: .leading)

                Spacer()

                HStack(spacing: 4) {
                    ForEach(plugin.formats) { format in
                        Text(format.shortLabel)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(isSelected ? .white : PlugsTheme.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                isSelected ? Color.black.opacity(0.24) : PlugsTheme.wellBg,
                                in: RoundedRectangle(cornerRadius: 3, style: .continuous)
                            )
                    }
                }

                if plugin.installedVersion != "Unknown" {
                    Text("v\(plugin.installedVersion)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : PlugsTheme.textMuted)
                        .frame(width: 64, alignment: .trailing)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                LinearGradient(
                    colors: isSelected
                        ? [PlugsTheme.cardSelectedTopLeft, PlugsTheme.cardSelectedBottomRight]
                        : [PlugsTheme.cardBg, PlugsTheme.cardBg],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(isSelected ? PlugsTheme.cardSelectedBorder : PlugsTheme.borderHairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Context Menu

    @ViewBuilder
    private func pluginContextMenu(for plugin: AudioPlugin) -> some View {
        Button {
            viewModel.openUpdateDestination(for: plugin)
        } label: {
            Label("Open Update / Hub App", systemImage: "arrow.down.circle")
        }

        Button {
            Task { await viewModel.checkUpdate(for: plugin.id) }
        } label: {
            Label("Check for Update", systemImage: "arrow.triangle.2.circlepath")
        }

        Button {
            Task { await viewModel.classifySinglePluginOnlineOrAI(plugin.id) }
        } label: {
            Label("Identify Function Category", systemImage: "tag")
        }

        Divider()

        Button {
            viewModel.revealInFinder(path: plugin.primaryPath)
        } label: {
            Label("Reveal in Finder", systemImage: "folder")
        }

        Button {
            viewModel.copyToClipboard(plugin.primaryPath)
        } label: {
            Label("Copy Primary Path", systemImage: "doc.on.doc")
        }

        Divider()

        Button(role: .destructive) {
            Task { await viewModel.prepareUninstall(for: plugin) }
        } label: {
            Label("Remove Plugin (All Formats)…", systemImage: "trash")
        }
    }

    // MARK: - Placeholders

    private var scanningPlaceholder: some View {
        VStack(spacing: 14) {
            UKPlugLogoView(size: 52, showLED: true)
            ProgressView()
                .controlSize(.small)
            Text("SCANNING AUDIO LIBRARIES")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(PlugsTheme.textPrimary)
            Text(viewModel.scanStage)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(PlugsTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyPlaceholder: some View {
        VStack(spacing: 12) {
            UKPlugLogoView(size: 46, showLED: false)
                .opacity(0.65)

            Text("NO PLUGINS MATCH")
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(PlugsTheme.textPrimary)

            Text(
                !viewModel.searchText.isEmpty
                    ? "No plugins matched \"\(viewModel.searchText)\" in \(viewModel.searchScope.rawValue)."
                    : "Choose another filter, mount your external drive, or run a fresh scan."
            )
            .font(.system(size: 12))
            .foregroundStyle(PlugsTheme.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 340)

            if !viewModel.searchText.isEmpty {
                Button("Clear Search") {
                    viewModel.searchText = ""
                }
                .buttonStyle(HardwareButtonStyle())
            } else {
                Button("Rescan Libraries") {
                    Task { await viewModel.scanAll() }
                }
                .buttonStyle(HardwareButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helpers

    private func shortGroupingLabel(_ mode: PluginGroupingMode) -> String {
        switch mode {
        case .none: return "None"
        case .fileType: return "Format"
        case .functionType: return "Function"
        case .manufacturer: return "Manufacturer"
        }
    }

    private func shortSortLabel(_ order: PluginSortOrder) -> String {
        switch order {
        case .nameAsc: return "Name"
        case .manufacturerAsc: return "Vendor"
        case .functionAsc: return "Function"
        case .fileType: return "Format"
        case .installedNewest: return "Installed"
        case .updatedNewest: return "Updated"
        case .updateStatus: return "Status"
        case .sizeDesc: return "Size"
        }
    }

    private func cleanGroupTitle(_ title: String) -> String {
        if let idx = title.lastIndex(of: "("), title.hasSuffix(")") {
            return String(title[..<idx]).trimmingCharacters(in: .whitespaces)
        }
        return title
    }

    private func ledColor(for status: UpdateStatus) -> Color {
        switch status {
        case .updateAvailable: return PlugsTheme.ledAmber
        case .upToDate: return PlugsTheme.ledGreen
        case .error: return PlugsTheme.ledRed
        case .checking: return PlugsTheme.accentBlue
        default: return PlugsTheme.ledOff
        }
    }

    private func ledIsLit(for status: UpdateStatus) -> Bool {
        switch status {
        case .updateAvailable, .upToDate, .error, .checking: return true
        default: return false
        }
    }
}

// MARK: - PlugHub-Style Hardware Plugin Card

private struct PluginRackCard: View {
    let plugin: AudioPlugin
    let isSelected: Bool
    let onSelect: () -> Void

    @State private var isHovered: Bool = false

    var body: some View {
        Button(action: onSelect) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: 5) {
                    Spacer(minLength: 2)

                    Text(plugin.name.uppercased())
                        .font(.system(size: 13.5, weight: .heavy, design: .default))
                        .tracking(0.3)
                        .foregroundStyle(isSelected ? .white : PlugsTheme.textPrimary)
                        .lineLimit(1)
                        .padding(.trailing, 18)

                    HStack(spacing: 6) {
                        Text(plugin.manufacturer)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.78) : PlugsTheme.textSecondary)
                            .lineLimit(1)

                        if plugin.isOnExternalDrive {
                            Image(systemName: "externaldrive.fill")
                                .font(.system(size: 9.5))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.85) : PlugsTheme.ledAmber)
                                .help("Installed on External Drive")
                        }
                    }

                    Spacer(minLength: 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 15)
                .padding(.vertical, 14)

                // Top-right hardware LED status indicator
                StudioLED(color: ledColor, isLit: ledIsLit, size: 7.5)
                    .padding(11)
            }
            .frame(height: 82)
            .background(cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(cardBorderColor, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        if isSelected {
            LinearGradient(
                colors: [PlugsTheme.cardSelectedTopLeft, PlugsTheme.cardSelectedBottomRight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            ZStack {
                isHovered ? PlugsTheme.cardHoverBg : PlugsTheme.cardBg
                // Subtle machined hardware top sheen
                LinearGradient(
                    colors: [Color.white.opacity(isHovered ? 0.045 : 0.025), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    private var cardBorderColor: Color {
        if isSelected { return PlugsTheme.cardSelectedBorder }
        return isHovered ? PlugsTheme.borderButton : PlugsTheme.borderCard
    }

    private var ledColor: Color {
        switch plugin.updateStatus {
        case .updateAvailable: return PlugsTheme.ledAmber
        case .upToDate: return PlugsTheme.ledGreen
        case .error: return PlugsTheme.ledRed
        case .checking: return PlugsTheme.accentBlue
        default: return PlugsTheme.ledOff
        }
    }

    private var ledIsLit: Bool {
        switch plugin.updateStatus {
        case .updateAvailable, .upToDate, .error, .checking: return true
        default: return false
        }
    }
}
