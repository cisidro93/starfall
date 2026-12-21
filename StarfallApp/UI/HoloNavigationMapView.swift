import SwiftUI
import simd
import StarfallGalaxy

enum HoloMapTab: String, CaseIterable, Identifiable, Sendable {
    case sectorGrid = "LOCAL SECTOR"
    case systemOrrery = "SYSTEM ORRERY"
    case galaxyMap = "GALAXY CHART"

    var id: String { rawValue }

    func stepped(by delta: Int) -> HoloMapTab {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return self }
        return all[(idx + delta + all.count) % all.count]
    }
}

struct HoloNavigationMapView: View {
    @ObservedObject var navManager: NavigationWaypointManager
    @ObservedObject var menuBridge: MenuControllerBridge
    let playerWorldPosition: SIMD3<Double>
    let hullName: String
    let fuelTons: Float
    let maxFuelTons: Float
    let isMassLocked: Bool
    let onEngageLocalJump: (NavigationWaypoint) -> Void
    let onClose: () -> Void

    @State private var selectedTab: HoloMapTab = .sectorGrid
    @State private var focusedWaypointIndex: Int = 0
    @FocusState private var isFocused: Bool

    private var currentList: [NavigationWaypoint] {
        switch selectedTab {
        case .sectorGrid: return navManager.localWaypoints
        case .systemOrrery: return navManager.systemBodyWaypoints
        case .galaxyMap: return navManager.nearbyStarWaypoints
        }
    }

    var body: some View {
        ZStack {
            StarfallTheme.Colors.canvasVoid.opacity(0.95).ignoresSafeArea()
            VStack(spacing: StarfallTheme.Spacing.md) {
                headerBar
                HStack(spacing: StarfallTheme.Spacing.md) {
                    leftWaypointList.frame(width: 318)
                    centerCanvas.frame(maxWidth: .infinity, maxHeight: .infinity)
                    rightDetailPanel.frame(width: 300)
                }
                footerBar
            }
            .padding(StarfallTheme.Spacing.md)
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onAppear { isFocused = true }
        .onChange(of: selectedTab) { _, _ in
            focusedWaypointIndex = 0
            CockpitAudioManager.shared.playUINavTick()
        }
        .onChange(of: menuBridge.actionTick) { _, _ in
            handleMenuAction(menuBridge.lastAction)
        }
        .onKeyPress(KeyEquivalent("[")) { selectedTab = selectedTab.stepped(by: -1); return .handled }
        .onKeyPress(KeyEquivalent("]")) { selectedTab = selectedTab.stepped(by: 1); return .handled }
        .onKeyPress(.upArrow) { moveSelection(by: -1); return .handled }
        .onKeyPress(.downArrow) { moveSelection(by: 1); return .handled }
        .onKeyPress(.return) { engageActive(); return .handled }
        .onKeyPress(.escape) {
            CockpitAudioManager.shared.playUICancel()
            onClose()
            return .handled
        }
    }

    private var headerBar: some View {
        StarfallPanelFrame(tone: .steel, isChamfered: true, showCornerTicks: true) {
            HStack(spacing: StarfallTheme.Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("NAV // \(navManager.currentSystem.name.uppercased())")
                        .font(StarfallTheme.Typography.stencilHeader)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    Text("\(navManager.primarySecurityText) • \(navManager.primaryEconomy.rawValue.uppercased()) • RANGE \(String(format: "%.1f LY", navManager.jumpRangeLY))")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                }
                Spacer(minLength: 0)
                ForEach(HoloMapTab.allCases) { tab in
                    StarfallTerminalButton(
                        title: tab.rawValue,
                        tone: selectedTab == tab ? .steel : .neutral,
                        isSelected: selectedTab == tab,
                        action: { selectedTab = tab }
                    )
                }
                StarfallTerminalButton(
                    title: "CLOSE [Y/B]",
                    tone: .caution,
                    action: {
                        CockpitAudioManager.shared.playUICancel()
                        onClose()
                    }
                )
            }
        }
    }

    private var leftWaypointList: some View {
        StarfallPanelFrame(
            title: selectedTab.rawValue,
            subtitle: "\(currentList.count) NODES",
            tone: .steel,
            showCornerTicks: true
        ) {
            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.xs) {
                    ForEach(Array(currentList.enumerated()), id: \.element.id) { idx, wp in
                        let isActive = navManager.activeWaypoint.id == wp.id
                        let isFocus = focusedWaypointIndex == idx
                        let dist = simd_length(wp.worldPosition - playerWorldPosition)
                        StarfallTacticalRow(
                            title: "\(wp.kind.iconName) \(wp.name.uppercased())",
                            subtitle: wp.subtitle,
                            tone: wp.kind.tone,
                            isSelected: isActive,
                            isFocused: isFocus
                        ) {
                            Text(NavigationWaypointManager.formatDistance(dist))
                                .font(StarfallTheme.Typography.telemetryValue)
                                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            focusedWaypointIndex = idx
                            navManager.selectWaypoint(wp)
                            CockpitAudioManager.shared.playTargetLock()
                        }
                    }
                }
            }
        }
    }

    private var centerCanvas: some View {
        StarfallPanelFrame(
            title: canvasTitle,
            subtitle: String(format: "FUEL %.1f / %.0f T", fuelTons, maxFuelTons),
            tone: .steel,
            isChamfered: true,
            showCornerTicks: true
        ) {
            switch selectedTab {
            case .sectorGrid:
                HoloSectorGridCanvas(
                    navManager: navManager,
                    playerWorldPosition: playerWorldPosition,
                    hullName: hullName
                )
            case .systemOrrery:
                HoloSystemOrreryCanvas(navManager: navManager)
            case .galaxyMap:
                HoloGalaxyChartCanvas(navManager: navManager)
            }
        }
    }

    private var canvasTitle: String {
        switch selectedTab {
        case .sectorGrid: return "\(navManager.currentSystem.name.uppercased()) ORBITAL SECTOR"
        case .systemOrrery: return "\(navManager.currentSystem.name.uppercased()) SYSTEM ORRERY"
        case .galaxyMap: return "GALACTIC PLANE (X/Z)"
        }
    }

    private var rightDetailPanel: some View {
        let wp = navManager.activeWaypoint
        let distMetres = simd_length(wp.worldPosition - playerWorldPosition)
        let isJump = wp.targetSystem != nil
        let hopInfo = wp.targetSystem.flatMap { navManager.resolveJumpHop(for: $0, jumpRangeLY: navManager.jumpRangeLY) }
        let fuelReq = hopInfo.map { NavigationWaypointManager.fuelRequiredTons(distanceLY: $0.distanceLY) } ?? 0.0
        let canJump = isJump ? (hopInfo != nil && fuelTons >= fuelReq && !isMassLocked) : (wp.supportsLocalJump && !isMassLocked)

        return StarfallPanelFrame(
            title: "TELEMETRY // LOCK",
            subtitle: wp.kind.rawValue,
            tone: wp.kind.tone,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
                Text(wp.name.uppercased())
                    .font(StarfallTheme.Typography.sectionTitle)
                    .foregroundStyle(wp.kind.tone.inkColor)
                Text(wp.subtitle)
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                Text(wp.detailText)
                    .font(StarfallTheme.Typography.body)
                    .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
                StarfallTelemetryReadout(label: "RANGE", value: NavigationWaypointManager.formatDistance(distMetres), tone: .steel, isCompact: true)

                if isJump {
                    if let hopInfo {
                        StarfallTelemetryReadout(label: "ROUTE", value: hopInfo.totalHops > 1 ? "\(hopInfo.totalHops) HOPS" : "DIRECT", tone: .nominal, isCompact: true)
                        StarfallTelemetryReadout(label: "HOP FUEL", value: String(format: "%.1f", fuelReq), unit: "T", tone: fuelTons >= fuelReq ? .steel : .alert, isCompact: true)
                    } else {
                        StarfallTelemetryReadout(label: "ROUTE", value: "OUT OF RANGE", tone: .alert, isCompact: true)
                    }
                }

                Spacer(minLength: 0)

                if isMassLocked {
                    StarfallStatusPip(label: "MASS LOCKED (>350M)", tone: .alert, isActive: true, isFilled: true)
                }

                StarfallTerminalButton(
                    title: isJump ? "ENGAGE PHASE TRANSIT" : "ENGAGE CRUISE",
                    tone: canJump ? .caution : .neutral,
                    isDisabled: !canJump,
                    fillsWidth: true,
                    action: engageActive
                )
            }
        }
    }

    private var footerBar: some View {
        HStack(spacing: StarfallTheme.Spacing.md) {
            StarfallStatusPip(label: "ASTROLUX CHART LINKED", tone: .nominal, isActive: true, isFilled: true)
            Spacer(minLength: 0)
            Text("[LB/RB] TAB   [D-PAD] SELECT   [A] ENGAGE   [B/Y] CLOSE")
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
        }
        .padding(.horizontal, StarfallTheme.Spacing.md)
        .padding(.vertical, StarfallTheme.Spacing.xs)
        .background(StarfallTheme.Colors.panelSurface)
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.standard)
        }
    }

    private func moveSelection(by delta: Int) {
        let list = currentList
        guard !list.isEmpty else { return }
        focusedWaypointIndex = (focusedWaypointIndex + delta + list.count) % list.count
        navManager.selectWaypoint(list[focusedWaypointIndex])
        CockpitAudioManager.shared.playUINavTick()
    }

    private func engageActive() {
        let wp = navManager.activeWaypoint
        guard wp.targetSystem != nil || wp.supportsLocalJump else {
            CockpitAudioManager.shared.playUICancel()
            return
        }
        CockpitAudioManager.shared.playUIConfirm()
        onEngageLocalJump(wp)
        onClose()
    }

    private func handleMenuAction(_ action: MenuControllerAction?) {
        switch action {
        case .prevTab: selectedTab = selectedTab.stepped(by: -1)
        case .nextTab: selectedTab = selectedTab.stepped(by: 1)
        case .up, .left: moveSelection(by: -1)
        case .down, .right: moveSelection(by: 1)
        case .confirm: engageActive()
        case .cancel, .togglePause:
            CockpitAudioManager.shared.playUICancel()
            onClose()
        case .none: break
        }
    }
}
