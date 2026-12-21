import SwiftUI

struct TopCommanderStatusBanner: View {
    let hud: FlightHUDTelemetry
    let onOpenTuningDrawer: () -> Void
    let onToggleAudioMute: () -> Void
    let onOpenPause: () -> Void

    var body: some View {
        StarfallPanelFrame(tone: .steel, isHUD: true, isChamfered: true, showCornerTicks: true) {
            VStack(spacing: 4) {
                HStack(spacing: StarfallTheme.Spacing.sm) {
                    Text(hud.currentSystemName.uppercased())
                        .font(StarfallTheme.Typography.stencilHeader)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    StarfallStatusPip(
                        label: hud.currentSystemSecurity,
                        tone: hud.currentSystemSecurity.contains("HIGH") ? .nominal : (hud.currentSystemSecurity.contains("MED") ? .caution : .alert),
                        isActive: true,
                        isFilled: true
                    )
                    Text("\(hud.credits.formatted(.number)) CR")
                        .font(StarfallTheme.Typography.telemetryValue)
                        .foregroundStyle(StarfallTheme.Colors.statusCaution)
                    Text(hud.cargoSummaryText)
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    Spacer(minLength: 0)
                    StarfallTerminalButton(
                        title: hud.isAudioMuted ? "MUTE" : "SFX",
                        tone: hud.isAudioMuted ? .caution : .neutral,
                        action: onToggleAudioMute
                    )
                    StarfallTerminalButton(title: "CFG", tone: .steel, action: onOpenTuningDrawer)
                    StarfallTerminalButton(title: "MENU", tone: .neutral, action: onOpenPause)
                }
                HStack(spacing: StarfallTheme.Spacing.sm) {
                    Text(hud.autopilotStatusText.isEmpty ? hud.statusBannerText : hud.autopilotStatusText)
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(hud.autopilotStatusText.isEmpty ? StarfallTheme.Colors.accentSteel : StarfallTheme.Colors.statusNominal)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if !hud.contextualPromptText.isEmpty {
                        Text(hud.contextualPromptText)
                            .font(StarfallTheme.Typography.label)
                            .foregroundStyle(StarfallTheme.Colors.statusCaution)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}

struct TacticalOverviewPanel: View {
    let hud: FlightHUDTelemetry
    @Binding var isExpanded: Bool
    @Binding var selectedCategory: OverviewCategory
    @Binding var selectedID: String?
    let onSelect: (OverviewContactItem) -> Void
    let onApproach: (OverviewContactItem) -> Void
    let onOrbit: (OverviewContactItem) -> Void
    let onTractor: () -> Void
    let onWarpOrDock: (OverviewContactItem) -> Void

    private var filteredItems: [OverviewContactItem] {
        guard selectedCategory != .all else { return hud.overviewContacts }
        return hud.overviewContacts.filter { $0.category == selectedCategory }
    }

    private var selectedItem: OverviewContactItem? {
        guard let selectedID else { return filteredItems.first }
        return hud.overviewContacts.first(where: { $0.id == selectedID }) ?? filteredItems.first
    }

    var body: some View {
        StarfallPanelFrame(
            title: isExpanded ? "TAC // CONTACTS" : nil,
            subtitle: isExpanded ? "\(filteredItems.count)" : nil,
            tone: .steel,
            isHUD: true,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xs) {
                if isExpanded {
                    categoryRow
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(filteredItems.prefix(12)) { item in
                                overviewRow(item)
                            }
                        }
                    }
                    .frame(maxHeight: 162)
                    if let target = selectedItem {
                        overviewActions(for: target)
                    }
                    StarfallTerminalButton(title: "COLLAPSE", tone: .neutral, fillsWidth: true, action: { isExpanded = false })
                } else {
                    StarfallTerminalButton(title: "CONTACTS (\(filteredItems.count))", tone: .steel, fillsWidth: true, action: { isExpanded = true })
                }
            }
        }
        .frame(width: isExpanded ? 292 : 168)
    }

    private var categoryRow: some View {
        HStack(spacing: 4) {
            ForEach(OverviewCategory.allCases) { cat in
                let short = cat == .miningLoot ? "MINE" : (cat == .navTraffic ? "NAV" : cat.rawValue)
                StarfallTerminalButton(
                    title: short,
                    tone: selectedCategory == cat ? .steel : .neutral,
                    isSelected: selectedCategory == cat,
                    action: { selectedCategory = cat }
                )
            }
        }
    }

    private func overviewRow(_ item: OverviewContactItem) -> some View {
        let tone: StarfallTone = item.isHostile ? .alert : (item.isCanister ? .nominal : (item.isAsteroid ? .caution : .steel))
        let isSelected = selectedItem?.id == item.id
        return HStack(spacing: 6) {
            StarfallStatusPip(tone: tone, isActive: true, isFilled: isSelected)
            Text(item.name)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(isSelected ? StarfallTheme.Colors.inkPrimary : tone.inkColor)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(item.distanceText)
                .font(StarfallTheme.Typography.telemetryValue)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(isSelected ? StarfallTheme.Colors.panelElevated : StarfallTheme.Colors.panelInset)
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(isSelected ? StarfallTheme.Colors.focusRing : StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            selectedID = item.id
            onSelect(item)
        }
    }

    private func overviewActions(for item: OverviewContactItem) -> some View {
        HStack(spacing: 4) {
            StarfallTerminalButton(title: "APPR", tone: .steel, action: { onApproach(item) })
            StarfallTerminalButton(title: "ORB", tone: .steel, action: { onOrbit(item) })
            StarfallTerminalButton(title: "TRC", tone: .nominal, action: onTractor)
            StarfallTerminalButton(title: item.isStation && hud.canDockAtStation ? "DOCK" : "JUMP", tone: .caution, action: { onWarpOrDock(item) })
        }
    }
}

struct LeftNavAndTargetPanel: View {
    let hud: FlightHUDTelemetry
    let onOpenNavMap: () -> Void
    let onCycleWaypoint: () -> Void
    let onEngageFSD: () -> Void
    let onDockAtStation: () -> Void
    let onCycleTarget: () -> Void
    let onCycleSubsystem: () -> Void

    var body: some View {
        StarfallPanelFrame(
            title: "NAV // TARGET",
            subtitle: hud.waypointDistanceText,
            tone: hud.hasLockedTarget ? .alert : .steel,
            isHUD: true,
            isChamfered: true,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Text(hud.waypointName.uppercased())
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(hud.waypointKind.tone.inkColor)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    StarfallTerminalButton(title: "MAP [Y]", tone: .steel, action: onOpenNavMap)
                    StarfallTerminalButton(title: "NEXT", tone: .neutral, action: onCycleWaypoint)
                    if hud.canDockAtStation {
                        StarfallTerminalButton(title: "DOCK", tone: .nominal, action: onDockAtStation)
                    } else {
                        StarfallTerminalButton(
                            title: hud.waypointIsInterstellar ? "JUMP" : "CRUISE",
                            tone: hud.isMassLocked ? .neutral : .caution,
                            isDisabled: hud.isMassLocked && !hud.waypointIsInterstellar,
                            action: onEngageFSD
                        )
                    }
                }
                Rectangle().fill(StarfallTheme.Colors.hairline).frame(height: StarfallTheme.Border.thin)
                if hud.hasLockedTarget {
                    Text("\(hud.targetName) • \(hud.targetDistanceText)")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.statusAlert)
                        .lineLimit(1)
                    HUDProgressBar(label: "SHD", frac: hud.targetShields / 100.0, tone: .steel)
                    HUDProgressBar(label: "HUL", frac: hud.targetHull / 100.0, tone: .alert)
                    HStack(spacing: 4) {
                        StarfallTerminalButton(title: "TGT [X]", tone: .alert, action: onCycleTarget)
                        StarfallTerminalButton(title: hud.targetSubsystem, tone: .neutral, action: onCycleSubsystem)
                    }
                } else {
                    HStack {
                        Text(hud.hasLockedAsteroid ? hud.lockedAsteroidName : "NO HOSTILE LOCK")
                            .font(StarfallTheme.Typography.label)
                            .foregroundStyle(hud.hasLockedAsteroid ? StarfallTheme.Colors.statusCaution : StarfallTheme.Colors.inkMuted)
                            .lineLimit(1)
                        Spacer()
                        StarfallTerminalButton(title: "LOCK [X]", tone: .steel, action: onCycleTarget)
                    }
                }
            }
        }
        .frame(width: 268)
    }
}

struct CenterSensorDiscConsole: View {
    let hud: FlightHUDTelemetry

    var body: some View {
        StarfallPanelFrame(tone: .steel, isHUD: true, isChamfered: true, showCornerTicks: true) {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 4) {
                        HUDProgressBar(label: "SHD", frac: hud.playerShields / 100.0, tone: hud.playerShields < 25 ? .alert : .steel)
                        HUDProgressBar(label: "HUL", frac: hud.playerHull / 100.0, tone: hud.playerHull < 35 ? .alert : .nominal)
                        HUDProgressBar(label: "FUEL", frac: hud.maxFuelTons > 0 ? hud.fuelTons / hud.maxFuelTons : 0, tone: hud.fuelTons < 4 ? .caution : .steel)
                    }
                    .frame(width: 112)

                    sensorDisc
                        .frame(width: 112, height: 68)

                    VStack(alignment: .leading, spacing: 4) {
                        HUDProgressBar(label: "WEP", frac: hud.weaponCapacitor / 100.0, tone: .caution)
                        HUDProgressBar(label: "HEAT", frac: hud.weaponHeat / 100.0, tone: hud.isWeaponOverheated || hud.weaponHeat > 75 ? .alert : .neutral)
                        Text(hud.cannonReloading ? "RELOAD..." : "MC \(hud.cannonAmmo)/\(hud.cannonMaxAmmo)")
                            .font(StarfallTheme.Typography.label)
                            .foregroundStyle(hud.cannonReloading ? StarfallTheme.Colors.statusCaution : StarfallTheme.Colors.inkSecondary)
                            .lineLimit(1)
                    }
                    .frame(width: 108)
                }
                HStack(spacing: 10) {
                    StarfallStatusPip(label: "HP", tone: hud.hardpointsDeployed ? .caution : .neutral, isActive: hud.hardpointsDeployed, isFilled: hud.hardpointsDeployed)
                    StarfallStatusPip(label: "GEAR", tone: hud.landingGearDeployed ? .nominal : .neutral, isActive: hud.landingGearDeployed, isFilled: hud.landingGearDeployed)
                    StarfallStatusPip(label: "SCOOP", tone: hud.cargoScoopDeployed ? .steel : .neutral, isActive: hud.cargoScoopDeployed, isFilled: hud.cargoScoopDeployed)
                    Spacer(minLength: 0)
                    Text("\(hud.radioSender): \(hud.radioMessage)")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(StarfallTheme.Colors.inkMuted)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: 368)
    }

    private var sensorDisc: some View {
        ZStack {
            Ellipse().fill(StarfallTheme.Colors.panelInset)
            Ellipse().strokeBorder(StarfallTheme.Colors.hairlineStrong, lineWidth: StarfallTheme.Border.standard)
            Ellipse().strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin).padding(12)
            ForEach(hud.sensorContacts) { c in
                let tone: StarfallTone = c.isHostile ? .alert : (c.isStation ? .nominal : (c.isWaypoint ? .caution : .steel))
                Circle()
                    .fill(tone.inkColor)
                    .frame(width: c.isLockedTarget ? 7 : 5, height: c.isLockedTarget ? 7 : 5)
                    .offset(x: CGFloat(c.discX) * 46, y: CGFloat(c.discZ) * 26)
            }
        }
    }
}

struct RightFlightAndPipsPanel: View {
    let hud: FlightHUDTelemetry
    let onToggleCamera: () -> Void
    let onToggleFlightAssist: () -> Void
    let onToggleAutoTrack: () -> Void
    let onTriggerBoost: () -> Void
    let onPipSYS: () -> Void
    let onPipENG: () -> Void
    let onPipWEP: () -> Void
    let onPipReset: () -> Void
    let onSetTouchPrimaryFire: (Bool) -> Void
    let onSetTouchSecondaryFire: (Bool) -> Void

    @State private var touchLaserOn = false
    @State private var touchCannonOn = false

    var body: some View {
        StarfallPanelFrame(
            title: "FLT // PIPS",
            subtitle: hud.isInBlueZone ? "OPT +35%" : (hud.flightAssistEnabled ? "FA ON" : "FA OFF"),
            tone: hud.isInBlueZone ? .nominal : .steel,
            isHUD: true,
            isChamfered: true,
            showCornerTicks: true
        ) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Int(hud.speedMetresPerSec.rounded())) m/s")
                        .font(StarfallTheme.Typography.telemetryHero)
                        .foregroundStyle(hud.isBoosting ? StarfallTheme.Colors.statusCaution : StarfallTheme.Colors.inkPrimary)
                    Spacer()
                    Text("THR \(Int((hud.throttle * 100).rounded()))%")
                        .font(StarfallTheme.Typography.telemetryValue)
                        .foregroundStyle(hud.isInBlueZone ? StarfallTheme.Colors.statusNominal : StarfallTheme.Colors.inkSecondary)
                }
                dynamicThrottleBar
                HStack(spacing: 4) {
                    StarfallTerminalButton(title: "SYS \(hud.sysPips)", tone: .steel, action: onPipSYS)
                    StarfallTerminalButton(title: "ENG \(hud.engPips)", tone: .nominal, action: onPipENG)
                    StarfallTerminalButton(title: "WEP \(hud.wepPips)", tone: .caution, action: onPipWEP)
                    StarfallTerminalButton(title: "RST", tone: .neutral, action: onPipReset)
                }
                HStack(spacing: 4) {
                    StarfallTerminalButton(title: "BST", tone: hud.boostChargeFraction >= 0.99 ? .caution : .neutral, action: onTriggerBoost)
                    StarfallTerminalButton(title: hud.flightAssistEnabled ? "FA" : "NEW", tone: hud.flightAssistEnabled ? .nominal : .caution, action: onToggleFlightAssist)
                    StarfallTerminalButton(title: hud.cameraMode == .cockpit ? "EXT" : "PIT", tone: .neutral, action: onToggleCamera)
                    StarfallTerminalButton(title: touchLaserOn ? "LS*" : "LS", tone: touchLaserOn ? .steel : .neutral, isSelected: touchLaserOn, action: {
                        touchLaserOn.toggle()
                        onSetTouchPrimaryFire(touchLaserOn)
                    })
                    StarfallTerminalButton(title: touchCannonOn ? "MC*" : "MC", tone: touchCannonOn ? .caution : .neutral, isSelected: touchCannonOn, action: {
                        touchCannonOn.toggle()
                        onSetTouchSecondaryFire(touchCannonOn)
                    })
                }
            }
        }
        .frame(width: 280)
        .onDisappear {
            touchLaserOn = false
            touchCannonOn = false
            onSetTouchPrimaryFire(false)
            onSetTouchSecondaryFire(false)
        }
    }

    private var dynamicThrottleBar: some View {
        let minF = CGFloat(max(0.0, min(0.9, hud.blueZoneMinFrac)))
        let maxF = CGFloat(max(Double(minF + 0.05), min(1.0, Double(hud.blueZoneMaxFrac))))
        let speedFrac = CGFloat(max(0.0, min(1.0, hud.speedMetresPerSec / max(1.0, hud.boostSpeed))))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight).fill(StarfallTheme.Colors.panelInset)
                RoundedRectangle(cornerRadius: StarfallTheme.Radius.none)
                    .fill(StarfallTheme.Colors.statusNominal.opacity(0.32))
                    .frame(width: geo.size.width * (maxF - minF))
                    .offset(x: geo.size.width * minF)
                Rectangle()
                    .fill(StarfallTheme.Colors.inkPrimary)
                    .frame(width: 3)
                    .offset(x: geo.size.width * speedFrac)
            }
        }
        .frame(height: 10)
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
        }
    }
}

private struct HUDProgressBar: View {
    let label: String
    let frac: Float
    let tone: StarfallTone

    var body: some View {
        let clamped = CGFloat(max(0.0, min(1.0, frac)))
        HStack(spacing: 4) {
            Text(label)
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkMuted)
                .frame(width: 38, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(StarfallTheme.Colors.panelInset)
                    Rectangle().fill(tone.inkColor).frame(width: geo.size.width * clamped)
                }
            }
            .frame(height: 8)
            .overlay {
                Rectangle().strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
            }
        }
    }
}
