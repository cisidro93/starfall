import SwiftUI

enum StarportFormat {
    static func credits(_ amount: Int) -> String { "\(amount.formatted(.number)) CR" }
    static func signedCredits(_ amount: Int) -> String { "+\(amount.formatted(.number)) CR" }
}

struct StarportEngineeringGridShape: Shape, Sendable {
    let spacing: CGFloat
    nonisolated init(spacing: CGFloat = 14) { self.spacing = spacing }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 0, rect.height > 0, spacing > 2 else { return path }
        var x = rect.minX + spacing
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            x += spacing
        }
        var y = rect.minY + spacing
        while y < rect.maxY {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
        return path
    }
}

struct HangarReticleOverlayShape: Shape, Sendable {
    let tickStep: CGFloat
    nonisolated init(tickStep: CGFloat = 18) { self.tickStep = tickStep }

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        guard rect.width > 24, rect.height > 24 else { return path }
        var x = rect.minX + 12
        var idx = 0
        while x < rect.maxX - 10 {
            let len: CGFloat = (idx % 3 == 0) ? 6 : 3
            path.move(to: CGPoint(x: x, y: rect.minY + 1))
            path.addLine(to: CGPoint(x: x, y: rect.minY + 1 + len))
            x += tickStep; idx += 1
        }
        var y = rect.minY + 12
        var rIdx = 0
        while y < rect.maxY - 10 {
            let len: CGFloat = (rIdx % 2 == 0) ? 6 : 3
            path.move(to: CGPoint(x: rect.maxX - 1, y: y))
            path.addLine(to: CGPoint(x: rect.maxX - 1 - len, y: y))
            y += tickStep; rIdx += 1
        }
        let cx = rect.midX, cy = rect.midY, gap: CGFloat = 7, arm: CGFloat = 14
        path.move(to: CGPoint(x: cx - arm, y: cy)); path.addLine(to: CGPoint(x: cx - gap, y: cy))
        path.move(to: CGPoint(x: cx + gap, y: cy)); path.addLine(to: CGPoint(x: cx + arm, y: cy))
        path.move(to: CGPoint(x: cx, y: cy - arm)); path.addLine(to: CGPoint(x: cx, y: cy - gap))
        path.move(to: CGPoint(x: cx, y: cy + gap)); path.addLine(to: CGPoint(x: cx, y: cy + arm))
        return path
    }
}

struct HangarBayArtworkFrame: View {
    let assetName: String
    let bayCode: String
    let title: String?
    let subtitle: String?
    let tone: StarfallTone
    let isFocused: Bool
    let height: CGFloat

    init(
        assetName: String, bayCode: String, title: String? = nil, subtitle: String? = nil,
        tone: StarfallTone = .steel, isFocused: Bool = false, height: CGFloat = 104
    ) {
        self.assetName = assetName; self.bayCode = bayCode; self.title = title
        self.subtitle = subtitle; self.tone = tone; self.isFocused = isFocused; self.height = height
    }

    private var frameBorderColor: Color { isFocused ? StarfallTheme.Colors.focusRing : tone.borderColor }
    private var frameBorderWidth: CGFloat { isFocused ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard }
    private var tickStrokeColor: Color { isFocused ? StarfallTheme.Colors.focusRing : tone.inkColor }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(assetName).resizable().scaledToFill()
                .frame(maxWidth: .infinity).frame(height: height).clipped()
            LinearGradient(
                colors: [StarfallTheme.Colors.canvasVoid.opacity(0.35), Color.clear, StarfallTheme.Colors.canvasVoid.opacity(0.92)],
                startPoint: .top, endPoint: .bottom
            )
            HangarReticleOverlayShape()
                .stroke(StarfallTheme.Colors.inkPrimary.opacity(0.28), lineWidth: StarfallTheme.Border.thin)
            VStack(alignment: .leading, spacing: 0) {
                bayTagBadge
                Spacer(minLength: 0)
                captionOverlay
            }
            .padding(StarfallTheme.Spacing.sm)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight))
        .overlay { RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight).strokeBorder(frameBorderColor, lineWidth: frameBorderWidth) }
        .overlay { TacticalCornerTicksShape().stroke(tickStrokeColor, lineWidth: StarfallTheme.Border.emphasis) }
    }

    private var bayTagBadge: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            StarfallStatusPip(tone: tone, isActive: true, isFilled: true)
            Text(bayCode.uppercased()).font(StarfallTheme.Typography.label).tracking(0.8).foregroundStyle(StarfallTheme.Colors.inkPrimary)
        }
        .padding(.horizontal, StarfallTheme.Spacing.xs).padding(.vertical, 2)
        .background(StarfallTheme.Colors.panelInset.opacity(0.90))
        .overlay { RoundedRectangle(cornerRadius: StarfallTheme.Radius.none).strokeBorder(StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.thin) }
    }

    @ViewBuilder
    private var captionOverlay: some View {
        if title != nil || subtitle != nil {
            VStack(alignment: .leading, spacing: 2) {
                if let title {
                    Text(title.uppercased()).font(StarfallTheme.Typography.stencilHeader).tracking(0.9)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary).lineLimit(1)
                }
                if let subtitle {
                    Text(subtitle.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(tone.inkColor).lineLimit(1)
                }
            }
        }
    }
}

struct StarportSegmentedGaugeBar: View {
    let label: String
    let valueText: String
    let ratio: Double
    let segments: Int
    let tone: StarfallTone

    init(label: String, valueText: String, ratio: Double, segments: Int = 8, tone: StarfallTone = .steel) {
        self.label = label; self.valueText = valueText; self.ratio = ratio
        self.segments = max(2, segments); self.tone = tone
    }

    private var litSegments: Int { Int((min(1.0, max(0.0, ratio)) * Double(segments)).rounded()) }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            Text(label.uppercased()).font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary).frame(width: 38, alignment: .leading)
            HStack(spacing: 2) {
                ForEach(0..<segments, id: \.self) { idx in
                    let lit = idx < litSegments
                    Rectangle().fill(lit ? tone.inkColor : StarfallTheme.Colors.panelInset).frame(height: 8)
                        .overlay { Rectangle().strokeBorder(lit ? tone.borderColor : StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin) }
                }
            }
            Text(valueText).font(StarfallTheme.Typography.telemetryValue)
                .foregroundStyle(StarfallTheme.Colors.inkPrimary).frame(minWidth: 66, alignment: .trailing)
        }
    }
}

struct OutfittingTierPipBar: View {
    let currentGrade: Int
    let maxGrade: Int
    private static let classLetters = ["D", "C", "B", "A"]

    init(currentGrade: Int, maxGrade: Int = 4) { self.currentGrade = currentGrade; self.maxGrade = maxGrade }
    private var activeTone: StarfallTone { currentGrade >= maxGrade ? .nominal : .steel }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            ForEach(1...maxGrade, id: \.self) { tier in
                let installed = tier <= currentGrade
                let letter = tier <= Self.classLetters.count ? Self.classLetters[tier - 1] : "\(tier)"
                HStack(spacing: StarfallTheme.Spacing.xxs) {
                    Rectangle().fill(installed ? activeTone.inkColor : StarfallTheme.Colors.panelInset).frame(width: 11, height: 11)
                        .overlay { Rectangle().strokeBorder(installed ? activeTone.inkColor : StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.standard) }
                    Text(letter).font(StarfallTheme.Typography.label)
                        .foregroundStyle(installed ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.inkMuted)
                }
                .padding(.horizontal, StarfallTheme.Spacing.xs).padding(.vertical, 3)
                .background(installed ? activeTone.fillColor : StarfallTheme.Colors.panelInset)
                .overlay {
                    RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                        .strokeBorder(installed ? activeTone.borderColor : StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
                }
            }
        }
    }
}

struct ControllerGlyphCallout: View {
    let glyph: String
    let label: String?
    let isHighlighted: Bool

    init(_ glyph: String, label: String? = nil, isHighlighted: Bool = false) {
        self.glyph = glyph; self.label = label; self.isHighlighted = isHighlighted
    }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            Text(glyph.uppercased()).font(StarfallTheme.Typography.label)
                .foregroundStyle(isHighlighted ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.accentSteel)
                .padding(.horizontal, StarfallTheme.Spacing.xs).padding(.vertical, 2)
                .background(StarfallTheme.Colors.panelInset)
                .overlay {
                    RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                        .strokeBorder(isHighlighted ? StarfallTheme.Colors.focusRing : StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.standard)
                }
            if let label {
                Text(label.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkSecondary)
            }
        }
    }
}

struct StarportSectionAccentBanner: View {
    let code: String
    let detail: String
    let tone: StarfallTone

    init(code: String, detail: String, tone: StarfallTone = .steel) {
        self.code = code; self.detail = detail; self.tone = tone
    }

    var body: some View {
        ZStack(alignment: .leading) {
            StarportEngineeringGridShape(spacing: 12)
                .stroke(StarfallTheme.Colors.hairline.opacity(0.45), lineWidth: StarfallTheme.Border.thin)
            HStack(spacing: StarfallTheme.Spacing.sm) {
                StarfallStatusPip(tone: tone, isActive: true, isFilled: true)
                Text(code.uppercased()).font(StarfallTheme.Typography.stencilHeader).tracking(1.0).foregroundStyle(StarfallTheme.Colors.inkPrimary)
                Rectangle().fill(StarfallTheme.Colors.hairlineStrong).frame(width: StarfallTheme.Border.standard, height: 14)
                Text(detail.uppercased()).font(StarfallTheme.Typography.label).foregroundStyle(StarfallTheme.Colors.inkSecondary).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, StarfallTheme.Spacing.sm).padding(.vertical, StarfallTheme.Spacing.xs)
        }
        .background(StarfallTheme.Colors.panelInset)
        .overlay { RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight).strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin) }
    }
}
