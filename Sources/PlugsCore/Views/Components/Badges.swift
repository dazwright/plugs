import Foundation
import SwiftUI

// MARK: - Studio Hardware Design System

/// Stealth-dark pro-audio hardware color palette and styling tokens for Plugs.
public enum PlugsTheme {
    // Surfaces
    public static let canvasBg = Color(red: 0.047, green: 0.047, blue: 0.055)       // #0C0C0E
    public static let sidebarBg = Color(red: 0.071, green: 0.071, blue: 0.078)      // #121214
    public static let inspectorBg = Color(red: 0.035, green: 0.035, blue: 0.043)    // #09090B
    public static let toolbarBg = Color(red: 0.063, green: 0.063, blue: 0.075)      // #101013
    public static let wellBg = Color(red: 0.020, green: 0.020, blue: 0.027)         // #050507
    public static let cardBg = Color(red: 0.067, green: 0.067, blue: 0.078)         // #111114
    public static let cardHoverBg = Color(red: 0.090, green: 0.090, blue: 0.106)    // #17171B
    public static let groupStripBg = Color(red: 0.063, green: 0.063, blue: 0.075)   // #101013
    public static let sidebarActiveBg = Color(red: 0.118, green: 0.118, blue: 0.133)// #1E1E22
    public static let buttonBg = Color(red: 0.086, green: 0.086, blue: 0.102)       // #16161A

    // Borders
    public static let borderHairline = Color(red: 0.118, green: 0.118, blue: 0.141) // #1E1E24
    public static let borderCard = Color(red: 0.145, green: 0.145, blue: 0.173)     // #25252C
    public static let borderButton = Color(red: 0.173, green: 0.173, blue: 0.204)   // #2C2C34

    // Selected Hardware Card Gradient (PlugHub cobalt-indigo rack accent)
    public static let cardSelectedTopLeft = Color(red: 0.102, green: 0.243, blue: 0.910)    // #1A3EE8
    public static let cardSelectedBottomRight = Color(red: 0.184, green: 0.165, blue: 0.784)// #2F2AC8
    public static let cardSelectedBorder = Color(red: 0.275, green: 0.431, blue: 1.0)       // #466EFF

    // Typography
    public static let textPrimary = Color(red: 0.910, green: 0.910, blue: 0.930)    // #E8E8ED
    public static let textSecondary = Color(red: 0.560, green: 0.560, blue: 0.600)  // #8F8F99
    public static let textMuted = Color(red: 0.365, green: 0.365, blue: 0.405)      // #5D5D67

    // Accents & Hardware LEDs
    public static let accentBlue = Color(red: 0.169, green: 0.541, blue: 0.886)     // #2B8AE2
    public static let accentIndigo = Color(red: 0.294, green: 0.333, blue: 0.965)   // #4B55F6
    public static let ledRed = Color(red: 1.0, green: 0.231, blue: 0.188)           // #FF3B30
    public static let ledAmber = Color(red: 0.961, green: 0.620, blue: 0.043)       // #F59E0B
    public static let ledGreen = Color(red: 0.133, green: 0.773, blue: 0.369)       // #22C55E
    public static let ledOff = Color(red: 0.153, green: 0.153, blue: 0.176)         // #27272D
    public static let dangerBg = Color(red: 0.220, green: 0.067, blue: 0.075)       // #381113
    public static let dangerBorder = Color(red: 0.490, green: 0.157, blue: 0.173)   // #7D282C
    public static let dangerText = Color(red: 0.941, green: 0.420, blue: 0.420)     // #F06B6B
}

// MARK: - UK Type G (BS 1363) Electrical Plug Logo

/// Crisp vector brand mark based on a UK 3-pin electrical plug (Type G / BS 1363):
/// one top vertical rectangular Earth pin + two lower horizontal rectangular Live/Neutral pins
/// set in a matte anodized studio hardware chassis with a subtle status LED.
public struct UKPlugLogoView: View {
    public var size: CGFloat
    public var showLED: Bool

    public init(size: CGFloat = 28, showLED: Bool = true) {
        self.size = size
        self.showLED = showLED
    }

    public var body: some View {
        let corner = size * 0.22

        ZStack {
            // Anodized matte chassis
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.15, green: 0.15, blue: 0.17),
                            Color(red: 0.07, green: 0.07, blue: 0.085)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            // Chamfered metallic outer hairline
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: max(0.75, size * 0.032)
                )

            // UK 3-pin rectangular geometry (BS 1363)
            Canvas { ctx, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height

                // Top vertical rectangular Earth pin
                let earthW = w * 0.145
                let earthH = h * 0.255
                let earthRect = CGRect(
                    x: (w - earthW) / 2,
                    y: h * 0.19,
                    width: earthW,
                    height: earthH
                )

                // Bottom-left & bottom-right horizontal rectangular Live / Neutral pins
                let pinW = w * 0.22
                let pinH = h * 0.135
                let lowerY = h * 0.61
                let leftRect = CGRect(x: w * 0.19, y: lowerY, width: pinW, height: pinH)
                let rightRect = CGRect(x: w - w * 0.19 - pinW, y: lowerY, width: pinW, height: pinH)

                let pinCorner = max(1.0, w * 0.025)
                let sleeveInset = -max(0.8, w * 0.028)

                for rect in [earthRect, leftRect, rightRect] {
                    // Recessed dark socket sleeve
                    let sleeveRect = rect.insetBy(dx: sleeveInset, dy: sleeveInset)
                    let sleevePath = Path(roundedRect: sleeveRect, cornerRadius: pinCorner * 1.4)
                    ctx.fill(sleevePath, with: .color(Color.black.opacity(0.72)))

                    // Satin metal rectangular prong
                    let prongPath = Path(roundedRect: rect, cornerRadius: pinCorner)
                    ctx.fill(
                        prongPath,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.87, green: 0.85, blue: 0.80),
                                Color(red: 0.60, green: 0.58, blue: 0.54)
                            ]),
                            startPoint: CGPoint(x: rect.minX, y: rect.minY),
                            endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                        )
                    )
                }

                // Subtle studio power LED in top-right corner
                if showLED {
                    let ledD = max(2.2, w * 0.085)
                    let ledRect = CGRect(
                        x: w * 0.77 - ledD / 2,
                        y: h * 0.21 - ledD / 2,
                        width: ledD,
                        height: ledD
                    )
                    ctx.fill(Path(ellipseIn: ledRect.insetBy(dx: -ledD * 0.4, dy: -ledD * 0.4)), with: .color(PlugsTheme.ledRed.opacity(0.32)))
                    ctx.fill(Path(ellipseIn: ledRect), with: .color(PlugsTheme.ledRed))
                }
            }
            .allowsHitTesting(false)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Plugs UK 3-Pin Logo")
    }
}

// MARK: - Hardware LED & Fieldset Chrome

/// Recessed hardware-style status LED dot (PlugHub card / status indicator).
public struct StudioLED: View {
    public var color: Color
    public var isLit: Bool
    public var size: CGFloat

    public init(color: Color, isLit: Bool = true, size: CGFloat = 8) {
        self.color = color
        self.isLit = isLit
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.55))
                .frame(width: size + 2, height: size + 2)

            Circle()
                .fill(isLit ? color : PlugsTheme.ledOff)
                .frame(width: size, height: size)
                .shadow(color: isLit ? color.opacity(0.75) : .clear, radius: isLit ? 4 : 0)
        }
    }
}

/// Bordered dark inspector box with a floating bold uppercase title sitting on the top border line.
public struct StudioFieldset<Content: View>: View {
    public let title: String
    public let backgroundColor: Color
    @ViewBuilder public let content: () -> Content

    public init(
        _ title: String,
        backgroundColor: Color = PlugsTheme.inspectorBg,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.backgroundColor = backgroundColor
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 13)
        .background(backgroundColor, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
        )
        .overlay(alignment: .topLeading) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .bold, design: .default))
                .tracking(0.8)
                .foregroundStyle(PlugsTheme.textPrimary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(backgroundColor)
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
                )
                .offset(x: 10, y: -10)
        }
        .padding(.top, 8)
    }
}

/// Minimalist 3x3 square dot-grid icon inspired by PlugHub's sidebar navigation.
public struct DotGridGlyph: View {
    public var color: Color
    public var size: CGFloat

    public init(color: Color = PlugsTheme.textSecondary, size: CGFloat = 11) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        let dot = max(2, size * 0.22)
        let gap = max(1.2, (size - dot * 3) / 2)
        VStack(spacing: gap) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: gap) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle()
                            .fill(color)
                            .frame(width: dot, height: dot)
                    }
                }
            }
        }
        .frame(width: size, height: size)
    }
}

/// Tactile flat dark hardware button style (replaces bubbly Material/AI buttons).
public struct HardwareButtonStyle: ButtonStyle {
    public enum Variant {
        case standard
        case primary
        case danger
    }

    public var variant: Variant

    public init(variant: Variant = .standard) {
        self.variant = variant
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(backgroundColor(pressed: configuration.isPressed), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
    }

    private var foregroundColor: Color {
        switch variant {
        case .standard: return PlugsTheme.textPrimary
        case .primary: return .white
        case .danger: return PlugsTheme.dangerText
        }
    }

    private func backgroundColor(pressed: Bool) -> Color {
        switch variant {
        case .standard:
            return pressed ? PlugsTheme.sidebarActiveBg : PlugsTheme.buttonBg
        case .primary:
            return pressed ? PlugsTheme.cardSelectedBottomRight : PlugsTheme.accentIndigo
        case .danger:
            return pressed ? PlugsTheme.dangerBorder.opacity(0.65) : PlugsTheme.dangerBg
        }
    }

    private var borderColor: Color {
        switch variant {
        case .standard: return PlugsTheme.borderButton
        case .primary: return PlugsTheme.cardSelectedBorder
        case .danger: return PlugsTheme.dangerBorder
        }
    }
}

// MARK: - Formatting Utilities

/// Formatting utilities shared across Plugs views.
public enum PlugsFormatters {
    public static func bytes(_ count: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
    }

    public static func shortDate(_ date: Date?) -> String {
        guard let date else { return "Unknown" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    public static func fullDateTime(_ date: Date?) -> String {
        guard let date else { return "Unknown" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

// MARK: - Monospace Technical Chips & Badges

/// Compact monospace rectangular chip for a plugin format (`AU`, `VST3`, `VST`, `Standalone`, etc.).
public struct FormatBadge: View {
    public let format: PluginFormat

    public init(format: PluginFormat) {
        self.format = format
    }

    public var body: some View {
        Text(format.shortLabel.uppercased())
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 2.5)
            .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .foregroundStyle(PlugsTheme.textPrimary)
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
            )
    }
}

/// Monospace hardware chip showing the plugin's musical function category.
public struct FunctionBadge: View {
    public let functionType: PluginFunctionType

    public init(functionType: PluginFunctionType) {
        self.functionType = functionType
    }

    public var body: some View {
        Text(functionType.rawValue.uppercased())
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            .foregroundStyle(functionType == .uncategorized ? PlugsTheme.textMuted : PlugsTheme.textPrimary)
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(PlugsTheme.borderCard, lineWidth: 1)
            )
    }
}

/// Monospace chip showing where an installation resides (`MAIN LIBRARY`, `USER LIBRARY`, `EXTERNAL`).
public struct ScopeBadge: View {
    public let scope: LibraryScope

    public init(scope: LibraryScope) {
        self.scope = scope
    }

    public var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(scope.isExternal ? PlugsTheme.ledAmber : PlugsTheme.textMuted)
                .frame(width: 5, height: 5)
            Text(scope.displayName.uppercased())
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(scope.isExternal ? PlugsTheme.ledAmber : PlugsTheme.textSecondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(scope.isExternal ? PlugsTheme.ledAmber.opacity(0.45) : PlugsTheme.borderCard, lineWidth: 1)
        )
    }
}

/// Status indicator showing whether an update is available, up to date, or managed by a Hub App.
public struct UpdateStatusBadge: View {
    public let status: UpdateStatus

    public init(status: UpdateStatus) {
        self.status = status
    }

    public var body: some View {
        HStack(spacing: 5) {
            if case .checking = status {
                ProgressView()
                    .controlSize(.mini)
                    .scaleEffect(0.7)
            } else {
                StudioLED(color: ledColor, isLit: isLit, size: 6)
            }
            Text(status.badgeText.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(PlugsTheme.wellBg, in: RoundedRectangle(cornerRadius: 3, style: .continuous))
        .foregroundStyle(textColor)
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }

    public var ledColor: Color {
        switch status {
        case .unchecked, .manualCheck: return PlugsTheme.ledOff
        case .checking: return PlugsTheme.accentBlue
        case .upToDate: return PlugsTheme.ledGreen
        case .updateAvailable: return PlugsTheme.ledAmber
        case .managedByHub(_, let installed, _, _): return installed ? PlugsTheme.accentBlue : PlugsTheme.textSecondary
        case .error: return PlugsTheme.ledRed
        }
    }

    public var isLit: Bool {
        switch status {
        case .unchecked, .manualCheck: return false
        case .managedByHub(_, let installed, _, _): return installed
        default: return true
        }
    }

    private var textColor: Color {
        switch status {
        case .updateAvailable: return PlugsTheme.ledAmber
        case .upToDate: return PlugsTheme.ledGreen
        case .error: return PlugsTheme.dangerText
        case .managedByHub(_, let installed, _, _): return installed ? PlugsTheme.accentBlue : PlugsTheme.textSecondary
        default: return PlugsTheme.textSecondary
        }
    }

    private var borderColor: Color {
        switch status {
        case .updateAvailable: return PlugsTheme.ledAmber.opacity(0.45)
        case .error: return PlugsTheme.dangerBorder
        default: return PlugsTheme.borderCard
        }
    }
}
