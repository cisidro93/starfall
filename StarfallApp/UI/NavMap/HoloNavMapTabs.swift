import SwiftUI
import simd
import StarfallGalaxy

struct HoloSectorGridCanvas: View {
    @ObservedObject var navManager: NavigationWaypointManager
    let playerWorldPosition: SIMD3<Double>
    let hullName: String

    private let cols = 16
    private let rows = 10

    private var playerGridCoord: (x: Int, y: Int) {
        let gx = Int(((playerWorldPosition.x + 800.0) / 1600.0) * Double(cols - 1))
        let gy = Int(((playerWorldPosition.z + 1100.0) / 1400.0) * Double(rows - 1))
        return (min(cols - 1, max(0, gx)), min(rows - 1, max(0, gy)))
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cellW = w / CGFloat(cols)
            let cellH = h / CGFloat(rows)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    var path = Path()
                    for c in 0...cols {
                        let x = CGFloat(c) * (size.width / CGFloat(cols))
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for r in 0...rows {
                        let y = CGFloat(r) * (size.height / CGFloat(rows))
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    ctx.stroke(path, with: .color(StarfallTheme.Colors.hairline), lineWidth: 0.75)
                }

                // Waypoint markers
                ForEach(navManager.localWaypoints) { wp in
                    let isSelected = navManager.activeWaypoint.id == wp.id
                    let px = (CGFloat(wp.sectorGridX) + 0.5) * cellW
                    let py = (CGFloat(wp.sectorGridY) + 0.5) * cellH
                    SectorGridMarker(title: wp.name, icon: wp.kind.iconName, tone: wp.kind.tone, isSelected: isSelected)
                        .position(x: px, y: py)
                        .onTapGesture {
                            navManager.selectWaypoint(wp)
                            CockpitAudioManager.shared.playTargetLock()
                        }
                }

                // Live player position marker
                let pg = playerGridCoord
                VStack(spacing: 2) {
                    Text("▲")
                        .font(StarfallTheme.Typography.sectionTitle)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    Text(hullName.uppercased())
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                }
                .position(x: (CGFloat(pg.x) + 0.5) * cellW, y: (CGFloat(pg.y) + 0.5) * cellH)
            }
            .background(StarfallTheme.Colors.panelInset)
        }
    }
}

private struct SectorGridMarker: View {
    let title: String
    let icon: String
    let tone: StarfallTone
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(icon)
                .font(StarfallTheme.Typography.sectionTitle)
                .foregroundStyle(tone.inkColor)
                .padding(4)
                .background(isSelected ? tone.fillColor : StarfallTheme.Colors.panelSurface)
                .overlay {
                    RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                        .strokeBorder(isSelected ? StarfallTheme.Colors.focusRing : tone.borderColor, lineWidth: isSelected ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard)
                }
            Text(shortTitle)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(isSelected ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.inkSecondary)
                .lineLimit(1)
        }
    }

    private var shortTitle: String {
        let first = title.split(separator: " ").prefix(2).joined(separator: " ")
        return first.uppercased()
    }
}

struct HoloSystemOrreryCanvas: View {
    @ObservedObject var navManager: NavigationWaypointManager

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
            let maxR = min(geo.size.width, geo.size.height) * 0.44
            let bodies = navManager.systemBodyWaypoints.filter { $0.kind == .planet }
            let starWP = navManager.systemBodyWaypoints.first(where: { $0.kind == .star })

            ZStack {
                StarfallTheme.Colors.panelInset
                Canvas { ctx, _ in
                    for idx in 0..<bodies.count {
                        let r = maxR * CGFloat(idx + 1) / CGFloat(max(1, bodies.count))
                        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                        ctx.stroke(Path(ellipseIn: rect), with: .color(StarfallTheme.Colors.hairline), lineWidth: 0.75)
                    }
                }

                if let starWP {
                    OrreryBodyNode(label: starWP.name.uppercased(), size: 22, tone: .caution, isSelected: navManager.activeWaypoint.id == starWP.id)
                        .position(center)
                        .onTapGesture {
                            navManager.selectWaypoint(starWP)
                            CockpitAudioManager.shared.playTargetLock()
                        }
                }

                ForEach(Array(bodies.enumerated()), id: \.element.id) { idx, wp in
                    let r = maxR * CGFloat(idx + 1) / CGFloat(max(1, bodies.count))
                    let angle = Double(idx) * 1.15 + 0.4
                    let x = center.x + CGFloat(cos(angle)) * r
                    let y = center.y + CGFloat(sin(angle)) * r
                    OrreryBodyNode(label: wp.name.uppercased(), size: 12, tone: .steel, isSelected: navManager.activeWaypoint.id == wp.id)
                        .position(x: x, y: y)
                        .onTapGesture {
                            navManager.selectWaypoint(wp)
                            CockpitAudioManager.shared.playTargetLock()
                        }
                }
            }
        }
    }
}

private struct OrreryBodyNode: View {
    let label: String
    let size: CGFloat
    let tone: StarfallTone
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 2) {
            Circle()
                .fill(tone.inkColor)
                .frame(width: size, height: size)
                .overlay {
                    if isSelected {
                        Circle()
                            .stroke(StarfallTheme.Colors.focusRing, lineWidth: StarfallTheme.Border.emphasis)
                            .frame(width: size + 10, height: size + 10)
                    }
                }
            Text(label)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(isSelected ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.inkSecondary)
                .lineLimit(1)
        }
    }
}

/// Plots nearby systems in relative galactic `(dx, dz)` coordinates centered on the player's current system.
struct HoloGalaxyChartCanvas: View {
    @ObservedObject var navManager: NavigationWaypointManager

    private let bubbleRadiusLY: Double = 20.0

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
            let radiusPx = min(geo.size.width, geo.size.height) * 0.43
            let originPos = navManager.currentSystem.summary.position

            ZStack {
                StarfallTheme.Colors.panelInset
                Canvas { ctx, _ in
                    // Reference 20 LY scan ring
                    let outerRect = CGRect(x: center.x - radiusPx, y: center.y - radiusPx, width: radiusPx * 2, height: radiusPx * 2)
                    ctx.stroke(Path(ellipseIn: outerRect), with: .color(StarfallTheme.Colors.hairline), lineWidth: 0.75)

                    // Dynamic ship jump range ring
                    let jumpFrac = CGFloat(min(1.0, navManager.jumpRangeLY / bubbleRadiusLY))
                    let jumpR = radiusPx * jumpFrac
                    let jumpRect = CGRect(x: center.x - jumpR, y: center.y - jumpR, width: jumpR * 2, height: jumpR * 2)
                    ctx.stroke(Path(ellipseIn: jumpRect), with: .color(StarfallTheme.Colors.accentSteel), style: StrokeStyle(lineWidth: 1.0, dash: [5, 4]))

                    // Plotted multi-hop route polyline
                    if navManager.plottedRoute.count >= 2 {
                        var routePath = Path()
                        for (idx, sys) in navManager.plottedRoute.enumerated() {
                            let pt = projectedPoint(for: sys.position, origin: originPos, center: center, radiusPx: radiusPx)
                            if idx == 0 { routePath.move(to: pt) }
                            else { routePath.addLine(to: pt) }
                        }
                        ctx.stroke(routePath, with: .color(StarfallTheme.Colors.statusCaution), lineWidth: 2.0)
                    }
                }

                // Current system anchor
                OrreryBodyNode(
                    label: "\(navManager.currentSystem.name.uppercased()) [HERE]",
                    size: 13,
                    tone: .nominal,
                    isSelected: true
                )
                .position(center)

                // Neighbor stars plotted relative to current system on (dx, dz) galactic plane
                ForEach(navManager.nearbyStarWaypoints) { wp in
                    if let nSys = wp.targetSystem {
                        let pt = projectedPoint(for: nSys.position, origin: originPos, center: center, radiusPx: radiusPx)
                        let distLY = simd_length(SIMD3<Double>(
                            nSys.position.x - originPos.x,
                            nSys.position.y - originPos.y,
                            nSys.position.z - originPos.z
                        ))
                        let inRange = distLY <= navManager.jumpRangeLY
                        let isSelected = navManager.activeWaypoint.id == wp.id
                        OrreryBodyNode(
                            label: nSys.name.uppercased(),
                            size: isSelected ? 11 : 8,
                            tone: isSelected ? .caution : (inRange ? .steel : .neutral),
                            isSelected: isSelected
                        )
                        .position(pt)
                        .onTapGesture {
                            navManager.selectWaypoint(wp)
                            CockpitAudioManager.shared.playTargetLock()
                        }
                    }
                }

                VStack {
                    Spacer()
                    HStack(spacing: StarfallTheme.Spacing.md) {
                        StarfallStatusPip(label: String(format: "RANGE %.1f LY", navManager.jumpRangeLY), tone: .steel, isActive: true, isFilled: true)
                        StarfallStatusPip(label: "20 LY SECTOR", tone: .neutral, isActive: true, isFilled: false)
                        StarfallStatusPip(label: "PLOTTED ROUTE", tone: .caution, isActive: !navManager.plottedRoute.isEmpty, isFilled: true)
                    }
                    .padding(.bottom, StarfallTheme.Spacing.xs)
                }
            }
        }
    }

    private func projectedPoint(for pos: GalacticPosition, origin: GalacticPosition, center: CGPoint, radiusPx: CGFloat) -> CGPoint {
        let dx = pos.x - origin.x
        let dz = pos.z - origin.z
        let nx = CGFloat(max(-1.0, min(1.0, dx / bubbleRadiusLY)))
        let nz = CGFloat(max(-1.0, min(1.0, dz / bubbleRadiusLY)))
        return CGPoint(x: center.x + nx * radiusPx, y: center.y - nz * radiusPx)
    }
}
