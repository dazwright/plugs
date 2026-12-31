import SwiftUI

public struct UninstallSheetView: View {
    @ObservedObject var viewModel: PlugsViewModel
    @Binding var plan: UninstallPlan

    public init(viewModel: PlugsViewModel, plan: Binding<UninstallPlan>) {
        self.viewModel = viewModel
        self._plan = plan
    }

    public var body: some View {
        VStack(spacing: 0) {
            header

            Rectangle()
                .fill(PlugsTheme.borderHairline)
                .frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    StudioFieldset("PLUGIN & STANDALONE FORMATS", backgroundColor: PlugsTheme.canvasBg) {
                        VStack(spacing: 8) {
                            ForEach($plan.items) { $item in
                                if item.kind == .pluginBundle || item.kind == .standaloneApp {
                                    uninstallRow(item: $item)
                                }
                            }
                        }
                    }

                    let hasSupport = plan.items.contains { $0.kind != .pluginBundle && $0.kind != .standaloneApp }
                    if hasSupport {
                        StudioFieldset("SUPPORT FILES (PREFERENCES, CACHES, PRESETS)", backgroundColor: PlugsTheme.canvasBg) {
                            VStack(spacing: 8) {
                                ForEach($plan.items) { $item in
                                    if item.kind != .pluginBundle && item.kind != .standaloneApp {
                                        uninstallRow(item: $item)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(18)
            }

            Rectangle()
                .fill(PlugsTheme.borderHairline)
                .frame(height: 1)

            footer
        }
        .frame(width: 680, height: 520)
        .background(PlugsTheme.canvasBg)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 12) {
            UKPlugLogoView(size: 34, showLED: true)

            VStack(alignment: .leading, spacing: 3) {
                Text("REMOVE \(plan.plugin.name.uppercased())")
                    .font(.system(size: 16, weight: .heavy))
                    .tracking(0.5)
                    .foregroundStyle(PlugsTheme.textPrimary)

                Text("Review every file before moving to macOS Trash. Nothing is permanently deleted until you empty Trash.")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textSecondary)
            }

            Spacer()
        }
        .padding(16)
        .background(PlugsTheme.sidebarBg)
    }

    private func uninstallRow(item: Binding<UninstallItem>) -> some View {
        let value = item.wrappedValue
        return HStack(alignment: .top, spacing: 10) {
            Toggle("", isOn: item.isSelected)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(value.displayName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(PlugsTheme.textPrimary)

                    if let format = value.format {
                        FormatBadge(format: format)
                    } else {
                        Text(value.kind.rawValue.uppercased())
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                            .foregroundStyle(PlugsTheme.textSecondary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
                            )
                    }

                    if value.requiresAdmin {
                        Text("ADMIN")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(PlugsTheme.ledAmber)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(PlugsTheme.ledAmber.opacity(0.14), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                    }

                    Spacer()

                    Text(PlugsFormatters.bytes(value.sizeBytes))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(PlugsTheme.textMuted)

                    Button {
                        viewModel.revealInFinder(path: value.path)
                    } label: {
                        Image(systemName: "folder")
                            .font(.system(size: 11))
                            .foregroundStyle(PlugsTheme.accentBlue)
                    }
                    .buttonStyle(.plain)
                    .help("Reveal in Finder")
                }

                Text(value.path)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textSecondary)
                    .lineLimit(2)

                if let note = value.note {
                    Text(note)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(PlugsTheme.textMuted)
                }
            }
        }
        .padding(9)
        .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(PlugsTheme.borderHairline, lineWidth: 1)
        )
    }

    private var footer: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(plan.selectedItems.count) OF \(plan.items.count) SELECTED • \(PlugsFormatters.bytes(plan.totalSelectedBytes))")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(PlugsTheme.textPrimary)
                if plan.requiresAdminElevation {
                    Text("macOS will prompt once for administrator permission to move system-library items.")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(PlugsTheme.ledAmber)
                }
            }

            Spacer()

            Button("Select All") {
                for idx in plan.items.indices {
                    plan.items[idx].isSelected = true
                }
            }
            .buttonStyle(HardwareButtonStyle())

            Button("Cancel") {
                viewModel.activeUninstallPlan = nil
            }
            .buttonStyle(HardwareButtonStyle())
            .keyboardShortcut(.cancelAction)

            Button {
                Task { await viewModel.executeActiveUninstall() }
            } label: {
                if viewModel.isUninstalling {
                    ProgressView()
                        .controlSize(.mini)
                        .padding(.horizontal, 12)
                } else {
                    Text("Move to Trash")
                }
            }
            .buttonStyle(HardwareButtonStyle(variant: .danger))
            .disabled(plan.selectedItems.isEmpty || viewModel.isUninstalling)
        }
        .padding(16)
        .background(PlugsTheme.sidebarBg)
    }
}
