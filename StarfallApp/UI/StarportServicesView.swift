import SwiftUI
import StarfallGalaxy

enum StarportServiceTab: String, CaseIterable, Identifiable, Sendable {
    case commodities = "COMMODITIES"
    case missions = "MISSION BOARD"
    case shipyard = "SHIPYARD"
    case outfitting = "OUTFITTING"
    case codex = "CODEX & LORE"

    var id: String { rawValue }

    var mfdHeader: String {
        switch self {
        case .commodities: return "MKT // EXCHANGE"
        case .missions: return "OPS // CONTRACTS"
        case .shipyard: return "DOCK // SHIPYARD"
        case .outfitting: return "FIT // OUTFITTING"
        case .codex: return "LOG // DISPATCH"
        }
    }

    var shortLabel: String {
        switch self {
        case .commodities: return "MARKET"
        case .missions: return "OPS"
        case .shipyard: return "SHIPYARD"
        case .outfitting: return "OUTFIT"
        case .codex: return "DISPATCH"
        }
    }

    func stepped(by delta: Int) -> StarportServiceTab {
        let all = Self.allCases
        guard let idx = all.firstIndex(of: self) else { return self }
        return all[(idx + delta + all.count) % all.count]
    }
}

enum StarportFocusRegion: Equatable, Sendable {
    case tabs
    case hangar
    case pane
}

struct StarportServicesView: View {
    @ObservedObject var commander: CommanderProfile
    @ObservedObject var navManager: NavigationWaypointManager
    @ObservedObject var menuBridge: MenuControllerBridge
    let onShipChanged: (ShipHullCatalogItem) -> Void
    let onRepairAndRefuel: () -> Void
    let onLaunchShip: () -> Void

    @State private var selectedTab: StarportServiceTab = .commodities
    @State private var focusRegion: StarportFocusRegion = .pane
    @State private var focusedHangarAction: Int = 0
    @State private var focusedRowIndex: Int = 0
    @State private var focusedSubAction: Int = 0
    @FocusState private var isConsoleFocused: Bool

    private var marketItems: [StationMarketListing] {
        let seed = abs(navManager.primaryStationName.hashValue % 997)
        return commander.marketListings(for: navManager.primaryEconomy, stationSeed: seed)
    }

    private var currentPaneItemCount: Int {
        switch selectedTab {
        case .commodities: return marketItems.count
        case .missions: return commander.data.activeMissions.count
        case .shipyard: return CommanderProfile.shipyardCatalog.count
        case .outfitting: return 4
        case .codex: return 5
        }
    }

    var body: some View {
        ZStack {
            StarfallTheme.Colors.canvasVoid.ignoresSafeArea()
            mainConsoleStack
        }
        .focusable()
        .focusEffectDisabled()
        .focused($isConsoleFocused)
        .onAppear { isConsoleFocused = true }
        .onChange(of: selectedTab) { _, _ in
            focusedRowIndex = 0
            focusedSubAction = 0
            CockpitAudioManager.shared.playUINavTick()
        }
        .onChange(of: focusRegion) { _, _ in CockpitAudioManager.shared.playUINavTick() }
        .onChange(of: focusedRowIndex) { _, _ in CockpitAudioManager.shared.playUINavTick() }
        .onChange(of: focusedSubAction) { _, _ in CockpitAudioManager.shared.playUINavTick() }
        .onChange(of: focusedHangarAction) { _, _ in CockpitAudioManager.shared.playUINavTick() }
        .onChange(of: menuBridge.actionTick) { _, _ in
            handleMenuBridgeAction(menuBridge.lastAction)
        }
        .modifier(
            StarportKeyNavigationModifier(
                onPrevTab: { switchTab(by: -1) },
                onNextTab: { switchTab(by: 1) },
                onMoveUp: { moveVertical(by: -1) },
                onMoveDown: { moveVertical(by: 1) },
                onMoveLeft: { moveHorizontal(by: -1) },
                onMoveRight: { moveHorizontal(by: 1) },
                onConfirm: { executeFocusedAction() },
                onCancel: { handleCancelAction() }
            )
        )
    }

    private var mainConsoleStack: some View {
        VStack(spacing: StarfallTheme.Spacing.md) {
            StarportHeaderBar(
                stationName: navManager.primaryStationName,
                systemName: navManager.currentSystem.name,
                economyName: navManager.primaryEconomy.rawValue,
                securityText: navManager.primarySecurityText,
                credits: commander.data.credits,
                selectedTab: $selectedTab,
                isTabBarFocused: focusRegion == .tabs,
                onSelectTab: { tab in
                    selectedTab = tab
                    focusRegion = .tabs
                },
                onLaunchShip: onLaunchShip
            )

            HStack(spacing: StarfallTheme.Spacing.md) {
                StarportLeftHangarColumn(
                    commander: commander,
                    isHangarFocused: focusRegion == .hangar,
                    focusedActionIndex: focusedHangarAction,
                    onFocusAction: { idx in
                        focusRegion = .hangar
                        focusedHangarAction = idx
                    },
                    onRepairAndRefuel: onRepairAndRefuel,
                    onLaunchShip: onLaunchShip
                )
                .frame(width: 328)

                StarportRightMainPane(
                    selectedTab: selectedTab,
                    commander: commander,
                    listings: marketItems,
                    isPaneFocused: focusRegion == .pane,
                    focusedRowIndex: $focusedRowIndex,
                    focusedSubAction: $focusedSubAction,
                    onFocusPane: { focusRegion = .pane },
                    onShipChanged: onShipChanged
                )
            }

            StarportControllerFooterBar(
                stationName: navManager.primaryStationName,
                focusRegion: focusRegion
            )
        }
        .padding(StarfallTheme.Spacing.md)
    }

    private func switchTab(by delta: Int) {
        selectedTab = selectedTab.stepped(by: delta)
        focusRegion = .pane
    }

    private func moveVertical(by delta: Int) {
        switch focusRegion {
        case .tabs:
            if delta > 0 { focusRegion = .pane }
        case .hangar:
            focusedHangarAction = min(2, max(0, focusedHangarAction + delta))
        case .pane:
            let count = currentPaneItemCount
            guard count > 0 else { return }
            focusedRowIndex = min(count - 1, max(0, focusedRowIndex + delta))
        }
    }

    private func moveHorizontal(by delta: Int) {
        switch focusRegion {
        case .tabs:
            selectedTab = selectedTab.stepped(by: delta)
        case .hangar:
            if delta > 0 { focusRegion = .pane }
        case .pane:
            if selectedTab == .commodities {
                if delta > 0 && focusedSubAction == 0 {
                    focusedSubAction = 1
                    return
                }
                if delta < 0 && focusedSubAction == 1 {
                    focusedSubAction = 0
                    return
                }
            }
            if delta < 0 { focusRegion = .hangar }
        }
    }

    private func executeFocusedAction() {
        switch focusRegion {
        case .tabs:
            focusRegion = .pane
        case .hangar:
            if focusedHangarAction == 0 {
                onRepairAndRefuel()
            } else if focusedHangarAction == 1 {
                if commander.redeemBounties() > 0 { CockpitAudioManager.shared.playUIConfirm() }
                else { CockpitAudioManager.shared.playUICancel() }
            } else {
                onLaunchShip()
            }
        case .pane:
            executeFocusedPaneRow()
        }
    }

    private func executeFocusedPaneRow() {
        switch selectedTab {
        case .commodities:
            guard marketItems.indices.contains(focusedRowIndex) else { return }
            let listing = marketItems[focusedRowIndex]
            let ok = focusedSubAction == 0 ? commander.buyCommodity(listing) : commander.sellCommodity(listing)
            if ok { CockpitAudioManager.shared.playUIConfirm() }
            else { CockpitAudioManager.shared.playUICancel() }
        case .missions:
            guard commander.data.activeMissions.indices.contains(focusedRowIndex) else { return }
            let mission = commander.data.activeMissions[focusedRowIndex]
            if commander.claimCompletedMission(mission.id) { CockpitAudioManager.shared.playUIConfirm() }
            else { CockpitAudioManager.shared.playUICancel() }
        case .shipyard:
            guard CommanderProfile.shipyardCatalog.indices.contains(focusedRowIndex) else { return }
            let hull = CommanderProfile.shipyardCatalog[focusedRowIndex]
            if commander.activeHull.id != hull.id && commander.buyOrActivateShip(hull) {
                CockpitAudioManager.shared.playUIConfirm()
                onShipChanged(hull)
            } else if commander.activeHull.id != hull.id {
                CockpitAudioManager.shared.playUICancel()
            }
        case .outfitting:
            let specs: [(String, Int)] = [("FSD", 18_000), ("SHIELD", 15_000), ("THRUSTER", 16_000), ("WEAPON", 20_000)]
            guard specs.indices.contains(focusedRowIndex) else { return }
            if commander.upgradeModule(kind: specs[focusedRowIndex].0, costCR: specs[focusedRowIndex].1) {
                CockpitAudioManager.shared.playUIConfirm()
            } else {
                CockpitAudioManager.shared.playUICancel()
            }
        case .codex:
            break
        }
    }

    private func handleCancelAction() {
        CockpitAudioManager.shared.playUICancel()
        if focusRegion == .tabs {
            onLaunchShip()
        } else {
            focusRegion = .tabs
        }
    }

    private func handleMenuBridgeAction(_ action: MenuControllerAction?) {
        switch action {
        case .prevTab: switchTab(by: -1)
        case .nextTab: switchTab(by: 1)
        case .up: moveVertical(by: -1)
        case .down: moveVertical(by: 1)
        case .left: moveHorizontal(by: -1)
        case .right: moveHorizontal(by: 1)
        case .confirm: executeFocusedAction()
        case .cancel: handleCancelAction()
        case .togglePause, .none: break
        }
    }
}

private struct StarportKeyNavigationModifier: ViewModifier {
    let onPrevTab: () -> Void
    let onNextTab: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onMoveLeft: () -> Void
    let onMoveRight: () -> Void
    let onConfirm: () -> Void
    let onCancel: () -> Void

    func body(content: Content) -> some View {
        content
            .onKeyPress(KeyEquivalent("[")) { onPrevTab(); return .handled }
            .onKeyPress(KeyEquivalent("]")) { onNextTab(); return .handled }
            .onKeyPress(.upArrow) { onMoveUp(); return .handled }
            .onKeyPress(.downArrow) { onMoveDown(); return .handled }
            .onKeyPress(.leftArrow) { onMoveLeft(); return .handled }
            .onKeyPress(.rightArrow) { onMoveRight(); return .handled }
            .onKeyPress(.return) { onConfirm(); return .handled }
            .onKeyPress(.space) { onConfirm(); return .handled }
            .onKeyPress(.escape) { onCancel(); return .handled }
    }
}

private struct StarportRightMainPane: View {
    let selectedTab: StarportServiceTab
    @ObservedObject var commander: CommanderProfile
    let listings: [StationMarketListing]
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    @Binding var focusedSubAction: Int
    let onFocusPane: () -> Void
    let onShipChanged: (ShipHullCatalogItem) -> Void

    private var panelSubtitle: String {
        switch selectedTab {
        case .commodities: return "HOLD \(commander.cargoUsedTons)/\(commander.data.cargoCapacity) T"
        case .missions: return "\(commander.data.activeMissions.count) ACTIVE"
        case .shipyard: return "\(CommanderProfile.shipyardCatalog.count) HULLS REGISTERED"
        case .outfitting: return commander.activeHull.name.uppercased()
        case .codex: return "STARFALL TELEMETRY ARCHIVE"
        }
    }

    var body: some View {
        StarfallPanelFrame(
            title: selectedTab.mfdHeader,
            subtitle: panelSubtitle,
            tone: .steel,
            isChamfered: false,
            isFocused: isPaneFocused,
            showCornerTicks: true
        ) {
            paneBody
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var paneBody: some View {
        switch selectedTab {
        case .commodities:
            CommoditiesMarketPane(
                commander: commander,
                listings: listings,
                isPaneFocused: isPaneFocused,
                focusedRowIndex: $focusedRowIndex,
                focusedSubAction: $focusedSubAction,
                onFocusPane: onFocusPane
            )
        case .missions:
            MissionBoardPane(
                commander: commander,
                isPaneFocused: isPaneFocused,
                focusedRowIndex: $focusedRowIndex,
                onFocusPane: onFocusPane
            )
        case .shipyard:
            ShipyardCatalogPane(
                commander: commander,
                isPaneFocused: isPaneFocused,
                focusedRowIndex: $focusedRowIndex,
                onFocusPane: onFocusPane,
                onShipChanged: onShipChanged
            )
        case .outfitting:
            OutfittingWorkshopPane(
                commander: commander,
                isPaneFocused: isPaneFocused,
                focusedRowIndex: $focusedRowIndex,
                onFocusPane: onFocusPane
            )
        case .codex:
            CodexAndHandbookPane(
                isPaneFocused: isPaneFocused,
                focusedRowIndex: $focusedRowIndex,
                onFocusPane: onFocusPane
            )
        }
    }
}
