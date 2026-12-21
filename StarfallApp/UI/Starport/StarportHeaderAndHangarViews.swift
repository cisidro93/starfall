import SwiftUI

struct StarportHeaderBar: View {
    let stationName: String
    let systemName: String
    let economyName: String
    let securityText: String
    let credits: Int
    @Binding var selectedTab: StarportServiceTab
    let isTabBarFocused: Bool
    let onSelectTab: (StarportServiceTab) -> Void
    let onLaunchShip: () -> Void

    private var securityTone: StarfallTone {
        if securityText.contains("HIGH") { return .nominal }
        if securityText.contains("MED") { return .caution }
        return .alert
    }

    private var sectorSubtitle: String {
        "\(systemName.uppercased()) // \(economyName.uppercased())"
    }

    var body: some View {
        StarfallPanelFrame(tone: .steel, isChamfered: true, isFocused: isTabBarFocused, showCornerTicks: true) {
            HStack(spacing: StarfallTheme.Spacing.sm) {
                stationIdentityBlock
                Spacer(minLength: StarfallTheme.Spacing.xs)
                tabNavigationStrip
                Spacer(minLength: StarfallTheme.Spacing.xs)
                StarfallTelemetryReadout(
                    label: "CR",
                    value: credits.formatted(.number),
                    tone: .steel,
                    isCompact: true
                )
                .frame(minWidth: 128)
                StarfallTerminalButton(title: "UNDOCK [B]", tone: .caution, action: onLaunchShip)
            }
        }
    }

    private var stationIdentityBlock: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xxs) {
            Text("BAY-04 // \(stationName.uppercased())")
                .font(StarfallTheme.Typography.stencilHeader)
                .tracking(1.0)
                .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                .lineLimit(1)
            HStack(spacing: StarfallTheme.Spacing.sm) {
                StarfallStatusPip(label: securityText, tone: securityTone, isActive: true, isFilled: true)
                Text(sectorSubtitle)
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    .lineLimit(1)
            }
        }
    }

    private var tabNavigationStrip: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            ControllerGlyphCallout("LB", isHighlighted: isTabBarFocused)
            ForEach(StarportServiceTab.allCases) { tab in
                let isSelected = selectedTab == tab
                StarfallTerminalButton(
                    title: tab.shortLabel,
                    tone: isSelected ? .steel : .neutral,
                    isSelected: isSelected,
                    isFocused: isTabBarFocused && isSelected,
                    action: { onSelectTab(tab) }
                )
            }
            ControllerGlyphCallout("RB", isHighlighted: isTabBarFocused)
        }
    }
}

struct StarportLeftHangarColumn: View {
    @ObservedObject var commander: CommanderProfile
    let isHangarFocused: Bool
    let focusedActionIndex: Int
    let onFocusAction: (Int) -> Void
    let onRepairAndRefuel: () -> Void
    let onLaunchShip: () -> Void

    private var hasBounties: Bool { commander.data.unclaimedBountiesCR > 0 }
    private var cargoText: String { "\(commander.cargoUsedTons)/\(commander.data.cargoCapacity)" }
    private var fuelText: String { String(format: "%.1f/%.0f", commander.data.fuelTons, commander.data.maxFuelTons) }
    private var jumpRangeText: String { String(format: "%.1f", commander.jumpRangeLY) }
    private var tractorText: String { String(format: "%.0f", commander.tractorRangeMetres) }
    private var bountyTitle: String { "BOUNTIES \(StarportFormat.signedCredits(commander.data.unclaimedBountiesCR))" }
    private var serviceFee: Int { commander.serviceRepairAndRefuelCost(missingHullPercent: 0.0) }
    private var serviceTitle: String {
        serviceFee > 0 ? "REFUEL & REPAIR (\(serviceFee.formatted(.number)) CR)" : "REFUEL & REPAIR [NOMINAL]"
    }

    var body: some View {
        StarfallPanelFrame(
            title: "BAY-04 // STATION",
            subtitle: commander.activeHull.id.uppercased(),
            tone: .steel,
            isChamfered: true,
            isFocused: isHangarFocused,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
                HangarBayArtworkFrame(
                    assetName: commander.activeHull.artworkAssetName,
                    bayCode: "CLAMP-04 LOCK",
                    title: commander.activeHull.name,
                    subtitle: commander.activeHull.roleTitle,
                    tone: .steel,
                    isFocused: isHangarFocused,
                    height: 104
                )
                commanderTelemetryBlock
                Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
                stationActionControls
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var commanderTelemetryBlock: some View {
        VStack(spacing: StarfallTheme.Spacing.xxs) {
            StarfallTelemetryReadout(label: "PILOT", value: commander.data.commanderName, tone: .neutral, isCompact: true)
            HStack(spacing: StarfallTheme.Spacing.xxs) {
                StarfallTelemetryReadout(label: "CARGO", value: cargoText, unit: "T", tone: .steel, isCompact: true)
                StarfallTelemetryReadout(label: "JUMP", value: jumpRangeText, unit: "LY", tone: .steel, isCompact: true)
            }
            HStack(spacing: StarfallTheme.Spacing.xxs) {
                StarfallTelemetryReadout(label: "FUEL", value: fuelText, unit: "T", tone: commander.data.fuelTons < 4.0 ? .caution : .nominal, isCompact: true)
                StarfallTelemetryReadout(label: "TRACTOR", value: tractorText, unit: "M", tone: .steel, isCompact: true)
            }
            StarfallTelemetryReadout(label: "COMBAT", value: commander.combatRankTitle, tone: .caution, isCompact: true)
            StarfallTelemetryReadout(label: "TRADE", value: commander.tradeRankTitle, tone: .nominal, isCompact: true)
            StarfallTelemetryReadout(label: "EXPLORE", value: commander.explorerRankTitle, tone: .neutral, isCompact: true)
        }
    }

    private var stationActionControls: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xs) {
            Text("DOCKING SERVICES")
                .font(StarfallTheme.Typography.label)
                .tracking(0.9)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)

            StarfallTerminalButton(
                title: serviceTitle,
                tone: .steel,
                isFocused: isHangarFocused && focusedActionIndex == 0,
                fillsWidth: true,
                action: {
                    onFocusAction(0)
                    onRepairAndRefuel()
                }
            )

            StarfallTerminalButton(
                title: bountyTitle,
                tone: hasBounties ? .nominal : .neutral,
                isFocused: isHangarFocused && focusedActionIndex == 1,
                isDisabled: !hasBounties,
                fillsWidth: true,
                action: {
                    onFocusAction(1)
                    if commander.redeemBounties() > 0 { CockpitAudioManager.shared.playUIConfirm() }
                    else { CockpitAudioManager.shared.playUICancel() }
                }
            )

            Spacer(minLength: StarfallTheme.Spacing.xxs)
            statusBannerWell

            StarfallTerminalButton(
                title: "UNDOCK & LAUNCH",
                tone: .caution,
                isFocused: isHangarFocused && focusedActionIndex == 2,
                fillsWidth: true,
                action: {
                    onFocusAction(2)
                    onLaunchShip()
                }
            )
        }
    }

    private var statusBannerWell: some View {
        HStack(alignment: .top, spacing: StarfallTheme.Spacing.xs) {
            StarfallStatusPip(tone: .nominal, isActive: true, isFilled: true)
                .padding(.top, 4)
            Text(commander.statusBannerMessage)
                .font(StarfallTheme.Typography.body)
                .foregroundStyle(StarfallTheme.Colors.statusNominal)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(StarfallTheme.Spacing.xs)
        .background(StarfallTheme.Colors.panelInset)
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
        }
    }
}

struct StarportControllerFooterBar: View {
    let stationName: String
    let focusRegion: StarportFocusRegion

    private var activeRegionText: String {
        switch focusRegion {
        case .tabs: return "MFD TABS"
        case .hangar: return "HANGAR DECK"
        case .pane: return "CONSOLE LIST"
        }
    }

    var body: some View {
        HStack(spacing: StarfallTheme.Spacing.md) {
            StarfallStatusPip(label: "CLAMP LOCKED // \(stationName)", tone: .nominal, isActive: true, isFilled: true)
            Text("FOCUS: \(activeRegionText)")
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.accentSteel)
            Spacer(minLength: 0)
            ControllerGlyphCallout("LB/RB", label: "TAB", isHighlighted: focusRegion == .tabs)
            ControllerGlyphCallout("D-PAD", label: "NAV", isHighlighted: focusRegion != .tabs)
            ControllerGlyphCallout("A", label: "EXEC", isHighlighted: true)
            ControllerGlyphCallout("B", label: "UNDOCK", isHighlighted: false)
        }
        .padding(.horizontal, StarfallTheme.Spacing.md)
        .padding(.vertical, StarfallTheme.Spacing.xs)
        .background(StarfallTheme.Colors.panelSurface)
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.standard)
        }
    }
}
