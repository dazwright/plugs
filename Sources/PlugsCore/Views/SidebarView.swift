import AppKit
import SwiftUI

public struct SidebarView: View {
    @ObservedObject var viewModel: PlugsViewModel
    @State private var showAllManufacturers: Bool = false

    public init(viewModel: PlugsViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Brand lockup below macOS window traffic lights
            brandHeader

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    // Primary library navigation
                    navRow(
                        title: "All Plugins",
                        filter: .all,
                        count: nil,
                        useDotGrid: true
                    )

                    navRow(
                        title: "Updates Available",
                        filter: .updatesAvailable,
                        systemIcon: "arrow.triangle.2.circlepath",
                        badgeCount: viewModel.updatesAvailableCount > 0 ? viewModel.updatesAvailableCount : nil,
                        badgeAccent: true
                    )

                    navRow(
                        title: "Main Library",
                        filter: .mainLibrary,
                        systemIcon: "internaldrive"
                    )

                    navRow(
                        title: "User Library",
                        filter: .userLibrary,
                        systemIcon: "person"
                    )

                    externalDriveRow

                    // Functions section
                    if !viewModel.presentFunctionTypes.isEmpty {
                        sectionHeading("FUNCTIONS")
                        ForEach(viewModel.presentFunctionTypes) { fn in
                            compactDotRow(
                                title: fn.rawValue,
                                count: viewModel.count(for: .functionType(fn)),
                                filter: .functionType(fn)
                            )
                        }
                    }

                    // Formats section
                    sectionHeading("FORMATS")
                    ForEach(PluginFormat.allCases) { format in
                        let count = viewModel.count(for: .format(format))
                        if count > 0 || [.au, .vst3, .vst, .standalone].contains(format) {
                            compactDotRow(
                                title: format.shortLabel == "VST" ? "VST2" : format.shortLabel,
                                count: count,
                                filter: .format(format)
                            )
                        }
                    }

                    // Manufacturers section
                    if !viewModel.allManufacturers.isEmpty {
                        HStack {
                            sectionHeading("VENDORS (\(viewModel.allManufacturers.count))")
                            Spacer()
                            if viewModel.allManufacturers.count > 8 {
                                Button(showAllManufacturers ? "Less" : "All") {
                                    showAllManufacturers.toggle()
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(PlugsTheme.accentBlue)
                                .padding(.top, 16)
                                .padding(.trailing, 14)
                            }
                        }

                        let visibleVendors = showAllManufacturers
                            ? viewModel.allManufacturers
                            : Array(viewModel.allManufacturers.prefix(8))

                        ForEach(visibleVendors, id: \.self) { vendor in
                            compactDotRow(
                                title: vendor,
                                count: viewModel.count(for: .manufacturer(vendor)),
                                filter: .manufacturer(vendor)
                            )
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)

            Rectangle()
                .fill(PlugsTheme.borderHairline)
                .frame(height: 1)

            bottomSettingsBar
        }
        .background(PlugsTheme.sidebarBg)
    }

    // MARK: - Brand Lockup (UK 3-Pin Plug Logo + PLUGS)

    private var brandHeader: some View {
        HStack(spacing: 10) {
            UKPlugLogoView(size: 28, showLED: true)

            Text("PLUGS")
                .font(.system(size: 16, weight: .heavy, design: .default))
                .tracking(1.4)
                .foregroundStyle(PlugsTheme.textPrimary)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 34) // Clears hidden-titlebar macOS traffic lights
        .padding(.bottom, 14)
    }

    // MARK: - Section Heading

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .tracking(1.0)
            .foregroundStyle(PlugsTheme.textMuted)
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 5)
    }

    // MARK: - Primary Nav Row

    private func navRow(
        title: String,
        filter: SidebarFilter,
        systemIcon: String? = nil,
        count: Int? = nil,
        badgeCount: Int? = nil,
        badgeAccent: Bool = false,
        useDotGrid: Bool = false
    ) -> some View {
        let isSelected = viewModel.sidebarFilter == filter

        return Button {
            viewModel.sidebarFilter = filter
        } label: {
            HStack(spacing: 10) {
                if useDotGrid {
                    DotGridGlyph(
                        color: isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary,
                        size: 11
                    )
                    .frame(width: 15)
                } else if let systemIcon {
                    Image(systemName: systemIcon)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary)
                        .frame(width: 15)
                }

                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary)
                    .lineLimit(1)

                Spacer()

                if let badge = badgeCount {
                    Text("\(badge)")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(badgeAccent ? PlugsTheme.ledAmber : PlugsTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            (badgeAccent ? PlugsTheme.ledAmber.opacity(0.16) : PlugsTheme.wellBg),
                            in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(badgeAccent ? PlugsTheme.ledAmber.opacity(0.35) : PlugsTheme.borderHairline, lineWidth: 1)
                        )
                } else if let count, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(PlugsTheme.textMuted)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                isSelected ? PlugsTheme.sidebarActiveBg : Color.clear,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }

    // MARK: - Compact Dot Row (Functions / Formats / Vendors)

    private func compactDotRow(
        title: String,
        count: Int,
        filter: SidebarFilter
    ) -> some View {
        let isSelected = viewModel.sidebarFilter == filter

        return Button {
            viewModel.sidebarFilter = filter
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textMuted)
                    .frame(width: 4, height: 4)
                    .padding(.leading, 4)

                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary)
                    .lineLimit(1)

                Spacer()

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(isSelected ? PlugsTheme.textSecondary : PlugsTheme.textMuted)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5.5)
            .background(
                isSelected ? PlugsTheme.sidebarActiveBg : Color.clear,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
    }

    // MARK: - External Drive Row

    private var externalDriveRow: some View {
        let isSelected = viewModel.sidebarFilter == .externalDrive
        let driveLabel: String = {
            if let name = viewModel.settings.scanConfig.externalDriveName, !name.isEmpty {
                return "External — \(name)"
            }
            return "External Drive"
        }()

        return HStack(spacing: 6) {
            Button {
                viewModel.sidebarFilter = .externalDrive
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "externaldrive")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary)
                        .frame(width: 15)

                    Text(driveLabel)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? PlugsTheme.textPrimary : PlugsTheme.textSecondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let path = viewModel.settings.scanConfig.externalDrivePath, !path.isEmpty {
                        StudioLED(
                            color: viewModel.externalDriveConnected ? PlugsTheme.ledGreen : PlugsTheme.ledAmber,
                            isLit: true,
                            size: 6
                        )
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button("Choose Folder or Drive…") {
                    viewModel.chooseExternalDriveFolderViaPanel()
                }
                if !viewModel.mountedVolumes.isEmpty {
                    Divider()
                    ForEach(viewModel.mountedVolumes) { vol in
                        Button {
                            viewModel.selectExternalDrive(vol)
                        } label: {
                            Label(vol.name, systemImage: "externaldrive")
                        }
                    }
                }
                if viewModel.settings.scanConfig.externalDrivePath != nil {
                    Divider()
                    Button("Disconnect External Drive", role: .destructive) {
                        viewModel.selectExternalDrive(nil)
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PlugsTheme.textMuted)
                    .frame(width: 18, height: 18)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            isSelected ? PlugsTheme.sidebarActiveBg : Color.clear,
            in: RoundedRectangle(cornerRadius: 5, style: .continuous)
        )
        .padding(.horizontal, 8)
    }

    // MARK: - Bottom Pinned Settings + Version

    private var bottomSettingsBar: some View {
        HStack {
            SettingsLink {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5))
                    Text("Settings")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .foregroundStyle(PlugsTheme.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer()

            Text("v1.0.0")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(PlugsTheme.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
