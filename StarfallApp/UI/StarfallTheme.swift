import SwiftUI

enum StarfallTone: String, CaseIterable, Sendable {
    case neutral, steel, nominal, caution, alert

    var inkColor: Color {
        switch self {
        case .neutral: StarfallTheme.Colors.inkPrimary; case .steel: StarfallTheme.Colors.accentSteel
        case .nominal: StarfallTheme.Colors.statusNominal; case .caution: StarfallTheme.Colors.statusCaution
        case .alert: StarfallTheme.Colors.statusAlert
        }
    }

    var borderColor: Color {
        switch self {
        case .neutral: StarfallTheme.Colors.hairlineStrong; case .steel: StarfallTheme.Colors.accentSteel.opacity(0.75)
        case .nominal: StarfallTheme.Colors.statusNominal.opacity(0.75); case .caution: StarfallTheme.Colors.statusCaution.opacity(0.75)
        case .alert: StarfallTheme.Colors.statusAlert.opacity(0.85)
        }
    }

    var fillColor: Color {
        switch self {
        case .neutral: StarfallTheme.Colors.panelElevated; case .steel: StarfallTheme.Colors.accentSteel.opacity(0.14)
        case .nominal: StarfallTheme.Colors.statusNominal.opacity(0.14); case .caution: StarfallTheme.Colors.statusCaution.opacity(0.14)
        case .alert: StarfallTheme.Colors.statusAlert.opacity(0.16)
        }
    }
}

enum StarfallTheme {
    enum Colors {
        static let canvasVoid: Color = Color(hex: 0x07090C)
        static let panelSurface: Color = Color(hex: 0x0D1117)
        static let panelSurfaceHUD: Color = Color(hex: 0x0D1117, alpha: 0.92)
        static let panelElevated: Color = Color(hex: 0x141A22)
        static let panelInset: Color = Color(hex: 0x090C10)
        static let hairline: Color = Color(hex: 0x26303D)
        static let hairlineStrong: Color = Color(hex: 0x3D4E61)
        static let focusRing: Color = Color(hex: 0xEBF1F6)
        static let inkPrimary: Color = Color(hex: 0xEBF1F6)
        static let inkSecondary: Color = Color(hex: 0x94A6B8)
        static let inkMuted: Color = Color(hex: 0x5A6B7D)
        static let accentSteel: Color = Color(hex: 0x7C9BB5)
        static let statusNominal: Color = Color(hex: 0x5EBA8A)
        static let statusCaution: Color = Color(hex: 0xD8A24A)
        static let statusAlert: Color = Color(hex: 0xE04F33)
        static func panelBackground(isHUD: Bool) -> Color { isHUD ? panelSurfaceHUD : panelSurface }
    }

    enum Radius {
        static let none: CGFloat = 0
        static let tight: CGFloat = 2
        static let panel: CGFloat = 4
    }

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
    }

    enum Border {
        static let thin: CGFloat = 0.75
        static let standard: CGFloat = 1.0
        static let emphasis: CGFloat = 1.5
        static let tickLength: CGFloat = 6.0
        static let chamfer: CGFloat = 10.0
    }

    enum Typography {
        static let stencilHeader: Font = .system(size: 15, weight: .heavy, design: .monospaced)
        static let sectionTitle: Font = .system(size: 16, weight: .bold, design: .monospaced)
        static let body: Font = .system(size: 14, weight: .regular, design: .monospaced)
        static let label: Font = .system(size: 14, weight: .semibold, design: .monospaced)
        static let telemetryValue: Font = .system(size: 15, weight: .bold, design: .monospaced).monospacedDigit()
        static let telemetryHero: Font = .system(size: 20, weight: .heavy, design: .monospaced).monospacedDigit()
        static let button: Font = .system(size: 14, weight: .bold, design: .monospaced)
    }
}

private extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

private extension View {
    func starfallBox(radius: CGFloat, fill: Color, border: Color, lineWidth: CGFloat) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(fill))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(border, lineWidth: lineWidth) }
    }
}

struct ChamferedInstrumentShape: InsettableShape, Sendable {
    let chamfer: CGFloat
    let insetAmount: CGFloat

    nonisolated init(chamfer: CGFloat = StarfallTheme.Border.chamfer, insetAmount: CGFloat = 0) {
        self.chamfer = chamfer
        self.insetAmount = insetAmount
    }

    nonisolated func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        var path = Path()
        guard r.width > 0, r.height > 0 else { return path }
        let c = max(0, min(chamfer, min(r.width, r.height) * 0.5))
        path.addLines([
            CGPoint(x: r.minX + c, y: r.minY), CGPoint(x: r.maxX - c, y: r.minY),
            CGPoint(x: r.maxX, y: r.minY + c), CGPoint(x: r.maxX, y: r.maxY - c),
            CGPoint(x: r.maxX - c, y: r.maxY), CGPoint(x: r.minX + c, y: r.maxY),
            CGPoint(x: r.minX, y: r.maxY - c), CGPoint(x: r.minX, y: r.minY + c)
        ])
        path.closeSubpath()
        return path
    }

    nonisolated func inset(by amount: CGFloat) -> ChamferedInstrumentShape {
        ChamferedInstrumentShape(chamfer: chamfer, insetAmount: insetAmount + amount)
    }
}

struct TacticalCornerTicksShape: Shape, Sendable {
    let tickLength: CGFloat

    nonisolated init(tickLength: CGFloat = StarfallTheme.Border.tickLength) {
        self.tickLength = tickLength
    }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 0, rect.height > 0 else { return path }
        let t = max(0, min(tickLength, min(rect.width, rect.height) * 0.5))
        path.addLines([CGPoint(x: rect.minX, y: rect.minY + t), CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.minX + t, y: rect.minY)])
        path.addLines([CGPoint(x: rect.maxX - t, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY + t)])
        path.addLines([CGPoint(x: rect.maxX, y: rect.maxY - t), CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.maxX - t, y: rect.maxY)])
        path.addLines([CGPoint(x: rect.minX + t, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY - t)])
        return path
    }
}

struct StarfallPanelFrame<Content: View>: View {
    let title: String?
    let subtitle: String?
    let tone: StarfallTone
    let isHUD: Bool
    let isChamfered: Bool
    let isFocused: Bool
    let showCornerTicks: Bool
    private let content: Content

    init(
        title: String? = nil, subtitle: String? = nil, tone: StarfallTone = .neutral,
        isHUD: Bool = false, isChamfered: Bool = false, isFocused: Bool = false,
        showCornerTicks: Bool = true, @ViewBuilder content: () -> Content
    ) {
        self.title = title; self.subtitle = subtitle; self.tone = tone
        self.isHUD = isHUD; self.isChamfered = isChamfered; self.isFocused = isFocused
        self.showCornerTicks = showCornerTicks; self.content = content()
    }

    private var surfaceColor: Color { StarfallTheme.Colors.panelBackground(isHUD: isHUD) }
    private var borderColor: Color { isFocused ? StarfallTheme.Colors.focusRing : (tone == .neutral ? StarfallTheme.Colors.hairline : tone.borderColor) }
    private var borderWidth: CGFloat { isFocused ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard }
    private var tickColor: Color { isFocused ? StarfallTheme.Colors.focusRing : (tone == .neutral ? StarfallTheme.Colors.hairlineStrong : tone.inkColor) }

    var body: some View {
        Group {
            if isChamfered {
                panelContent
                    .background(ChamferedInstrumentShape().fill(surfaceColor))
                    .clipShape(ChamferedInstrumentShape())
                    .overlay { ChamferedInstrumentShape().strokeBorder(borderColor, lineWidth: borderWidth) }
            } else {
                panelContent
                    .clipShape(RoundedRectangle(cornerRadius: StarfallTheme.Radius.panel))
                    .starfallBox(radius: StarfallTheme.Radius.panel, fill: surfaceColor, border: borderColor, lineWidth: borderWidth)
            }
        }
        .overlay {
            if showCornerTicks { TacticalCornerTicksShape().stroke(tickColor, lineWidth: StarfallTheme.Border.emphasis) }
        }
    }

    private var panelContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            content.padding(StarfallTheme.Spacing.md)
        }
    }

    private var headerColor: Color { tone == .neutral ? StarfallTheme.Colors.inkPrimary : tone.inkColor }

    @ViewBuilder
    private var headerBar: some View {
        if title != nil || subtitle != nil {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: StarfallTheme.Spacing.sm) {
                    if let title {
                        Text(title.uppercased()).font(StarfallTheme.Typography.stencilHeader).tracking(1.1).foregroundStyle(headerColor)
                    }
                    Spacer(minLength: 0)
                    if let subtitle {
                        Text(subtitle.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    }
                }
                .padding(.horizontal, StarfallTheme.Spacing.md).padding(.vertical, StarfallTheme.Spacing.sm)
                Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
            }
        }
    }
}

struct StarfallTacticalRow<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let tone: StarfallTone
    let isSelected: Bool
    let isFocused: Bool
    private let trailing: Trailing

    init(
        title: String, subtitle: String? = nil, tone: StarfallTone = .neutral,
        isSelected: Bool = false, isFocused: Bool = false, @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title; self.subtitle = subtitle; self.tone = tone
        self.isSelected = isSelected; self.isFocused = isFocused; self.trailing = trailing()
    }

    private var rowFill: Color { (isSelected || isFocused) ? StarfallTheme.Colors.panelElevated : StarfallTheme.Colors.panelInset }
    private var rowBorderColor: Color {
        isFocused ? StarfallTheme.Colors.focusRing : (isSelected ? (tone == .neutral ? StarfallTheme.Colors.hairlineStrong : tone.borderColor) : StarfallTheme.Colors.hairline)
    }
    private var rowBorderWidth: CGFloat { isFocused ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(StarfallTheme.Typography.label).foregroundStyle(tone == .neutral ? StarfallTheme.Colors.inkPrimary : tone.inkColor)
                if let subtitle {
                    Text(subtitle).font(StarfallTheme.Typography.body).foregroundStyle(StarfallTheme.Colors.inkSecondary)
                }
            }
            Spacer(minLength: StarfallTheme.Spacing.sm)
            trailing
        }
        .padding(.horizontal, StarfallTheme.Spacing.md)
        .padding(.vertical, StarfallTheme.Spacing.sm)
        .starfallBox(radius: StarfallTheme.Radius.tight, fill: rowFill, border: rowBorderColor, lineWidth: rowBorderWidth)
    }
}

extension StarfallTacticalRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, tone: StarfallTone = .neutral, isSelected: Bool = false, isFocused: Bool = false) {
        self.init(title: title, subtitle: subtitle, tone: tone, isSelected: isSelected, isFocused: isFocused) { EmptyView() }
    }
}

struct StarfallTerminalButton: View {
    let title: String
    let tone: StarfallTone
    let isSelected: Bool
    let isFocused: Bool
    let isDisabled: Bool
    let fillsWidth: Bool
    let action: () -> Void

    init(
        title: String, tone: StarfallTone = .steel, isSelected: Bool = false,
        isFocused: Bool = false, isDisabled: Bool = false, fillsWidth: Bool = false, action: @escaping () -> Void
    ) {
        self.title = title; self.tone = tone; self.isSelected = isSelected
        self.isFocused = isFocused; self.isDisabled = isDisabled; self.fillsWidth = fillsWidth; self.action = action
    }

    private var labelColor: Color { isDisabled ? StarfallTheme.Colors.inkMuted : (isFocused ? StarfallTheme.Colors.inkPrimary : tone.inkColor) }
    private var fillColor: Color {
        if isDisabled { return StarfallTheme.Colors.panelInset }
        if isFocused || isSelected { return tone == .neutral ? StarfallTheme.Colors.panelElevated : tone.fillColor }
        return StarfallTheme.Colors.panelElevated
    }
    private var borderColor: Color {
        if isDisabled { return StarfallTheme.Colors.hairline }
        return isFocused ? StarfallTheme.Colors.focusRing : (isSelected ? tone.inkColor : tone.borderColor)
    }
    private var borderWidth: CGFloat { (isFocused || isSelected) && !isDisabled ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard }

    var body: some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(StarfallTheme.Typography.button).tracking(0.8).foregroundStyle(labelColor)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .padding(.horizontal, StarfallTheme.Spacing.md).padding(.vertical, StarfallTheme.Spacing.sm)
                .starfallBox(radius: StarfallTheme.Radius.tight, fill: fillColor, border: borderColor, lineWidth: borderWidth)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

struct StarfallTelemetryReadout: View {
    let label: String
    let value: String
    let unit: String?
    let tone: StarfallTone
    let isCompact: Bool

    init(label: String, value: String, unit: String? = nil, tone: StarfallTone = .neutral, isCompact: Bool = false) {
        self.label = label; self.value = value; self.unit = unit; self.tone = tone; self.isCompact = isCompact
    }

    private var valueColor: Color { tone == .neutral ? StarfallTheme.Colors.inkPrimary : tone.inkColor }

    @ViewBuilder
    private var unitLabel: some View {
        if let unit { Text(unit).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkMuted) }
    }

    var body: some View {
        Group {
            if isCompact {
                HStack(alignment: .firstTextBaseline, spacing: StarfallTheme.Spacing.xs) {
                    Text(label.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    Spacer(minLength: StarfallTheme.Spacing.xs)
                    Text(value).font(StarfallTheme.Typography.telemetryValue).foregroundStyle(valueColor)
                    unitLabel
                }
            } else {
                VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xxs) {
                    Text(label.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: StarfallTheme.Spacing.xxs) {
                        Text(value).font(StarfallTheme.Typography.telemetryHero).foregroundStyle(valueColor)
                        unitLabel
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, StarfallTheme.Spacing.sm)
        .padding(.vertical, StarfallTheme.Spacing.xs)
        .starfallBox(radius: StarfallTheme.Radius.tight, fill: StarfallTheme.Colors.panelInset, border: StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
    }
}

struct StarfallStatusPip: View {
    let label: String?
    let tone: StarfallTone
    let isActive: Bool
    let isFilled: Bool

    init(label: String? = nil, tone: StarfallTone = .nominal, isActive: Bool = true, isFilled: Bool = true) {
        self.label = label; self.tone = tone; self.isActive = isActive; self.isFilled = isFilled
    }

    private var pipFill: Color { isActive ? (isFilled ? tone.inkColor : Color.clear) : StarfallTheme.Colors.panelInset }
    private var pipStroke: Color { isActive ? tone.inkColor : StarfallTheme.Colors.inkMuted }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            Rectangle().fill(pipFill).frame(width: 8, height: 8)
                .overlay { Rectangle().strokeBorder(pipStroke, lineWidth: StarfallTheme.Border.standard) }
            if let label {
                Text(label.uppercased()).font(StarfallTheme.Typography.label)
                    .foregroundStyle(isActive ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.inkMuted)
            }
        }
    }
}
