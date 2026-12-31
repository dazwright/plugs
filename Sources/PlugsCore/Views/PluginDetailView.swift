import SwiftUI

public struct PluginDetailView: View {
    @ObservedObject var viewModel: PlugsViewModel
    public let plugin: AudioPlugin
    public var onClose: (() -> Void)?

    public init(viewModel: PlugsViewModel, plugin: AudioPlugin, onClose: (() -> Void)? = nil) {
        self.viewModel = viewModel
        self.plugin = plugin
        self.onClose = onClose
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                inspectorHeader
                infoFieldset
                tagsAndFunctionFieldset
                installationsFieldset
                actionsFieldset
            }
            .padding(20)
        }
        .background(PlugsTheme.inspectorBg)
    }

    // MARK: - Inspector Header (Vendor + Close × + Bold Uppercase Title + Monospace Summary)

    private var inspectorHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Button {
                    viewModel.openManufacturerWebsite(for: plugin)
                } label: {
                    Text(plugin.manufacturer)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(PlugsTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .help("Open \(plugin.manufacturer) website")

                Spacer()

                if let onClose {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(PlugsTheme.accentBlue)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Close Inspector")
                }
            }

            Text(plugin.name.uppercased())
                .font(.system(size: 21, weight: .heavy, design: .default))
                .tracking(0.4)
                .foregroundStyle(PlugsTheme.textPrimary)
                .textSelection(.enabled)

            if let summary = plugin.summary, !summary.isEmpty {
                Text(summary)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("\(plugin.functionType.rawValue) plugin by \(plugin.manufacturer). \(plugin.installations.count) installed format\(plugin.installations.count == 1 ? "" : "s") totaling \(PlugsFormatters.bytes(plugin.totalSizeBytes)).")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Fieldset 1: INFO

    private var infoFieldset: some View {
        StudioFieldset("INFO") {
            VStack(alignment: .leading, spacing: 8) {
                infoRow(label: "DEVELOPER:", value: plugin.manufacturer)

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("VERSION:")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(PlugsTheme.textMuted)
                        .frame(width: 86, alignment: .leading)

                    HStack(spacing: 8) {
                        Text(plugin.installedVersion)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(PlugsTheme.textPrimary)
                            .textSelection(.enabled)

                        if case .updateAvailable(let latest, _, _) = plugin.updateStatus {
                            Text("(UPDATE → \(latest))")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(PlugsTheme.ledAmber)
                        }
                    }
                }

                infoRow(
                    label: "FORMATS:",
                    value: plugin.formats.map(\.shortLabel).joined(separator: "  ")
                )

                infoRow(label: "ARCH:", value: plugin.architectureSummary.rawValue)
                infoRow(label: "INSTALLED:", value: PlugsFormatters.shortDate(plugin.installedDate))
                infoRow(label: "UPDATED:", value: PlugsFormatters.shortDate(plugin.lastUpdatedDate))
                infoRow(label: "SIZE:", value: PlugsFormatters.bytes(plugin.totalSizeBytes))

                if let primaryPath = plugin.installations.first?.path {
                    infoRow(label: "PATH:", value: primaryPath, wrap: true)
                }

                if let bundleID = plugin.bundleIdentifiers.first {
                    infoRow(label: "BUNDLE ID:", value: bundleID, wrap: true)
                }

                if let website = plugin.manufacturerInfo?.websiteURL, let url = URL(string: website) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("WEBSITE:")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(PlugsTheme.textMuted)
                            .frame(width: 86, alignment: .leading)

                        Link(url.host ?? website, destination: url)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(PlugsTheme.accentBlue)
                    }
                }
            }
        }
    }

    private func infoRow(label: String, value: String, wrap: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(PlugsTheme.textMuted)
                .frame(width: 86, alignment: .leading)

            Text(value)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(PlugsTheme.textPrimary)
                .textSelection(.enabled)
                .lineLimit(wrap ? nil : 1)
                .fixedSize(horizontal: false, vertical: wrap)
        }
    }

    // MARK: - Fieldset 2: TAGS & FUNCTION

    private var tagsAndFunctionFieldset: some View {
        StudioFieldset("TAGS & FUNCTION") {
            VStack(alignment: .leading, spacing: 10) {
                // Monospace technical chips
                FlowTagRow(spacing: 6) {
                    FunctionBadge(functionType: plugin.functionType)

                    ForEach(plugin.scopes, id: \.self) { scope in
                        ScopeBadge(scope: scope)
                    }

                    ForEach(plugin.formats) { format in
                        FormatBadge(format: format)
                    }
                }

                Rectangle()
                    .fill(PlugsTheme.borderHairline)
                    .frame(height: 1)

                HStack(spacing: 8) {
                    Picker("Category", selection: Binding(
                        get: { plugin.functionType },
                        set: { newValue in
                            viewModel.setManualFunctionType(newValue, for: plugin.id)
                        }
                    )) {
                        ForEach(PluginFunctionType.allCases) { fn in
                            Text(fn.rawValue).tag(fn)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 195)

                    Button {
                        Task { await viewModel.classifySinglePluginOnlineOrAI(plugin.id) }
                    } label: {
                        if viewModel.isRunningAIClassification {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.75)
                        } else {
                            Text("Auto-Identify")
                        }
                    }
                    .buttonStyle(HardwareButtonStyle())
                    .disabled(viewModel.isRunningAIClassification)
                }

                Text("SOURCE: \(plugin.classificationSource.rawValue.uppercased())")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textMuted)
            }
        }
    }

    // MARK: - Fieldset 3: INSTALLED FILES

    private var installationsFieldset: some View {
        StudioFieldset("INSTALLED FILES (\(plugin.installations.count))") {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(plugin.installations) { install in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            FormatBadge(format: install.format)
                            ScopeBadge(scope: install.scope)

                            Spacer()

                            Text(PlugsFormatters.bytes(install.sizeBytes))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(PlugsTheme.textMuted)

                            Button {
                                viewModel.revealInFinder(path: install.path)
                            } label: {
                                Image(systemName: "folder")
                                    .font(.system(size: 11))
                                    .foregroundStyle(PlugsTheme.accentBlue)
                            }
                            .buttonStyle(.plain)
                            .help("Reveal in Finder")

                            Button {
                                viewModel.copyToClipboard(install.path)
                            } label: {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 11))
                                    .foregroundStyle(PlugsTheme.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .help("Copy File Path")
                        }

                        Text(install.path)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(PlugsTheme.textSecondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(9)
                    .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(PlugsTheme.borderHairline, lineWidth: 1)
                    )
                }
            }
        }
    }

    // MARK: - Fieldset 4: ACTIONS & UPDATES

    private var actionsFieldset: some View {
        StudioFieldset("ACTIONS") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    UpdateStatusBadge(status: plugin.updateStatus)
                    Spacer()
                }

                Text(updateDescription)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                FlowTagRow(spacing: 8) {
                    Button(primaryUpdateButtonTitle) {
                        viewModel.openUpdateDestination(for: plugin)
                    }
                    .buttonStyle(HardwareButtonStyle(variant: hasUpdateOrInstalledHub ? .primary : .standard))

                    Button("Check Update") {
                        Task { await viewModel.checkUpdate(for: plugin.id) }
                    }
                    .buttonStyle(HardwareButtonStyle())

                    Button("Reveal in Finder") {
                        viewModel.revealInFinder(path: plugin.primaryPath)
                    }
                    .buttonStyle(HardwareButtonStyle())

                    Button("Remove Plugin") {
                        Task { await viewModel.prepareUninstall(for: plugin) }
                    }
                    .buttonStyle(HardwareButtonStyle(variant: .danger))
                }
            }
        }
    }

    private var hasUpdateOrInstalledHub: Bool {
        if case .updateAvailable = plugin.updateStatus { return true }
        return false
    }

    private var updateDescription: String {
        switch plugin.updateStatus {
        case .updateAvailable(let latest, _, _):
            return "v\(latest) available (installed: v\(plugin.installedVersion))."
        case .upToDate(let latest):
            if let latest {
                return "Up to date on v\(latest)."
            }
            return "Installed version is up to date."
        case .managedByHub(let hubName, let isInstalled, _, _):
            return isInstalled
                ? "Updates managed via \(hubName) (installed on this Mac)."
                : "Distributed via \(hubName). Launch vendor downloads page to install."
        case .manualCheck:
            return "No public feed detected. Verify releases on \(plugin.manufacturer)'s downloads page."
        case .checking:
            return "Checking release feeds and vendor hub status…"
        case .unchecked:
            return "Run Check Update to query Sparkle feeds, releases, or vendor hub status."
        case .error(let msg):
            return "Check failed: \(msg)"
        }
    }

    private var primaryUpdateButtonTitle: String {
        switch plugin.updateStatus {
        case .updateAvailable(let latest, _, _):
            return "Get v\(latest)"
        case .managedByHub(let hubName, let isInstalled, _, _):
            return isInstalled ? "Open \(hubName)" : "\(plugin.manufacturer) Downloads"
        default:
            return "Vendor Updates"
        }
    }
}

// MARK: - Lightweight Wrapping Flow Layout for Monospace Chips & Hardware Buttons

private struct FlowTagRow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                maxLineWidth = max(maxLineWidth, x - spacing)
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        maxLineWidth = max(maxLineWidth, max(0, x - spacing))
        let resolvedWidth = maxWidth.isFinite ? maxWidth : maxLineWidth
        return CGSize(width: resolvedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
    }
}
