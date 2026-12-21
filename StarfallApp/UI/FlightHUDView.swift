import SwiftUI

struct FlightHUDView: View {
    let hud: FlightHUDTelemetry
    let minimalHUDMode: Bool
    let onToggleCamera: () -> Void
    let onToggleFlightAssist: () -> Void
    let onToggleAutoTrack: () -> Void
    let onToggleAudioMute: () -> Void
    let onTriggerBoost: () -> Void
    let onSetThrottle: (Float) -> Void
    let onOpenNavMap: () -> Void
    let onCycleWaypoint: () -> Void
    let onEngageFSD: () -> Void
    let onDockAtStation: () -> Void
    let onCycleTarget: () -> Void
    let onCycleSubsystem: () -> Void
    let onPipSYS: () -> Void
    let onPipENG: () -> Void
    let onPipWEP: () -> Void
    let onPipReset: () -> Void
    let onOpenTuningDrawer: () -> Void
    let onOpenPause: () -> Void
    let onSelectOverviewItem: (OverviewContactItem) -> Void
    let onOverviewApproach: (OverviewContactItem) -> Void
    let onOverviewOrbit: (OverviewContactItem) -> Void
    let onOverviewTractor: () -> Void
    let onOverviewWarpOrDock: (OverviewContactItem) -> Void
    let onSetTouchPrimaryFire: (Bool) -> Void
    let onSetTouchSecondaryFire: (Bool) -> Void

    @State private var showOverviewExpanded: Bool = true
    @State private var selectedOverviewCategory: OverviewCategory = .all
    @State private var selectedOverviewID: String? = nil

    var body: some View {
        ZStack {
            CenterSpatialHUDOverlay(hud: hud)

            VStack(spacing: StarfallTheme.Spacing.xs) {
                if !minimalHUDMode {
                    TopCommanderStatusBanner(
                        hud: hud,
                        onOpenTuningDrawer: onOpenTuningDrawer,
                        onToggleAudioMute: onToggleAudioMute,
                        onOpenPause: onOpenPause
                    )
                    .padding(.horizontal, StarfallTheme.Spacing.md)
                    .padding(.top, StarfallTheme.Spacing.xs)

                    HStack(alignment: .top) {
                        Spacer()
                        TacticalOverviewPanel(
                            hud: hud,
                            isExpanded: $showOverviewExpanded,
                            selectedCategory: $selectedOverviewCategory,
                            selectedID: $selectedOverviewID,
                            onSelect: onSelectOverviewItem,
                            onApproach: onOverviewApproach,
                            onOrbit: onOverviewOrbit,
                            onTractor: onOverviewTractor,
                            onWarpOrDock: onOverviewWarpOrDock
                        )
                        .padding(.trailing, StarfallTheme.Spacing.md)
                    }
                }

                Spacer(minLength: 0)

                if !minimalHUDMode {
                    bottomConsoleDeck
                }
            }
        }
    }

    private var bottomConsoleDeck: some View {
        HStack(alignment: .bottom, spacing: StarfallTheme.Spacing.xs) {
            LeftNavAndTargetPanel(
                hud: hud,
                onOpenNavMap: onOpenNavMap,
                onCycleWaypoint: onCycleWaypoint,
                onEngageFSD: onEngageFSD,
                onDockAtStation: onDockAtStation,
                onCycleTarget: onCycleTarget,
                onCycleSubsystem: onCycleSubsystem
            )
            Spacer(minLength: 0)
            CenterSensorDiscConsole(hud: hud)
            Spacer(minLength: 0)
            RightFlightAndPipsPanel(
                hud: hud,
                onToggleCamera: onToggleCamera,
                onToggleFlightAssist: onToggleFlightAssist,
                onToggleAutoTrack: onToggleAutoTrack,
                onTriggerBoost: onTriggerBoost,
                onPipSYS: onPipSYS,
                onPipENG: onPipENG,
                onPipWEP: onPipWEP,
                onPipReset: onPipReset,
                onSetTouchPrimaryFire: onSetTouchPrimaryFire,
                onSetTouchSecondaryFire: onSetTouchSecondaryFire
            )
        }
        .padding(.horizontal, StarfallTheme.Spacing.md)
        .padding(.bottom, StarfallTheme.Spacing.xs)
    }
}
