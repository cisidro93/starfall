import SwiftUI

struct ShipyardCatalogPane: View {
    @ObservedObject var commander: CommanderProfile
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    let onFocusPane: () -> Void
    let onShipChanged: (ShipHullCatalogItem) -> Void

    private var ownedCount: Int {
        CommanderProfile.shipyardCatalog.filter { commander.isHullOwned($0.id) }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            StarportSectionAccentBanner(
                code: "DOCK // SHIPYARD",
                detail: "5 SPECIALIZED SPACEFRAMES • OWNED HULLS STORED IN HANGAR",
                tone: .steel
            )

            HStack(spacing: StarfallTheme.Spacing.sm) {
                StarfallTelemetryReadout(label: "ACTIVE", value: commander.activeHull.name.uppercased(), tone: .steel, isCompact: true)
                StarfallTelemetryReadout(label: "FLEET", value: "\(ownedCount)/\(CommanderProfile.shipyardCatalog.count)", tone: .nominal, isCompact: true)
                StarfallTelemetryReadout(label: "BALANCE", value: commander.data.credits.formatted(.number), unit: "CR", tone: .caution, isCompact: true)
            }

            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.sm) {
                    ForEach(Array(CommanderProfile.shipyardCatalog.enumerated()), id: \.element.id) { index, hull in
                        ShipyardHullCardView(
                            hull: hull,
                            bayIndex: index + 1,
                            isActive: commander.activeHull.id == hull.id,
                            isOwned: commander.isHullOwned(hull.id),
                            canAfford: commander.data.credits >= hull.priceCR,
                            isFocused: isPaneFocused && focusedRowIndex == index,
                            onSelectCard: {
                                onFocusPane()
                                focusedRowIndex = index
                            },
                            onAction: {
                                onFocusPane()
                                focusedRowIndex = index
                                if commander.buyOrActivateShip(hull) {
                                    CockpitAudioManager.shared.playUIConfirm()
                                    onShipChanged(hull)
                                } else {
                                    CockpitAudioManager.shared.playUICancel()
                                }
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct ShipyardHullCardView: View {
    let hull: ShipHullCatalogItem
    let bayIndex: Int
    let isActive: Bool
    let isOwned: Bool
    let canAfford: Bool
    let isFocused: Bool
    let onSelectCard: () -> Void
    let onAction: () -> Void

    private var statusTone: StarfallTone {
        if isActive { return .steel }
        if isOwned { return .nominal }
        return canAfford ? .caution : .neutral
    }

    private var bayCode: String {
        if isActive { return "BAY-0\(bayIndex) // ACTIVE" }
        if isOwned { return "BAY-0\(bayIndex) // STORED" }
        return "BAY-0\(bayIndex) // STOCK"
    }

    private var buttonTitle: String {
        if isActive { return "ACTIVE HULL" }
        if isOwned { return "BOARD HULL" }
        return "BUY \(hull.priceCR.formatted(.number)) CR"
    }

    private var cardFill: Color {
        (isFocused || isActive) ? StarfallTheme.Colors.panelElevated : StarfallTheme.Colors.panelInset
    }

    private var cardBorder: Color {
        isFocused ? StarfallTheme.Colors.focusRing : (isActive ? StarfallTheme.Colors.accentSteel : StarfallTheme.Colors.hairline)
    }

    private var cardBorderWidth: CGFloat {
        (isFocused || isActive) ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard
    }

    private var speedText: String { "\(Int(hull.flightSpec.maxSpeed))/\(Int(hull.flightSpec.boostSpeed))" }
    private var shieldText: String { "\(Int(hull.baseShieldHP)) MJ" }
    private var cargoText: String { "\(hull.cargoCapacity) T" }
    private var tractorText: String { "\(Int(hull.tractorRangeMetres)) M" }
    private var auxSpecsLine: String {
        let jump = String(format: "+%.1f LY", hull.jumpRangeBonusLY)
        let dps = String(format: "x%.2f", hull.weaponDamageMultiplier)
        return "MINING \(hull.miningYieldBonus)X // JUMP \(jump) // WEP \(dps)"
    }

    var body: some View {
        HStack(alignment: .center, spacing: StarfallTheme.Spacing.md) {
            HangarBayArtworkFrame(
                assetName: hull.artworkAssetName,
                bayCode: bayCode,
                tone: statusTone,
                isFocused: isFocused,
                height: 102
            )
            .frame(width: 164)

            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xs) {
                HStack(spacing: StarfallTheme.Spacing.sm) {
                    Text(hull.name.uppercased())
                        .font(StarfallTheme.Typography.sectionTitle)
                        .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                    Text("// \(hull.roleTitle.uppercased())")
                        .font(StarfallTheme.Typography.label)
                        .foregroundStyle(statusTone.inkColor)
                        .lineLimit(1)
                }

                Text(hull.summary)
                    .font(StarfallTheme.Typography.body)
                    .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    .lineLimit(2)

                hullGaugesGrid

                Text(auxSpecsLine)
                    .font(StarfallTheme.Typography.label)
                    .foregroundStyle(StarfallTheme.Colors.inkMuted)
            }

            Spacer(minLength: StarfallTheme.Spacing.xs)

            StarfallTerminalButton(
                title: buttonTitle,
                tone: statusTone,
                isSelected: isActive,
                isFocused: isFocused && !isActive,
                isDisabled: isActive,
                action: onAction
            )
        }
        .padding(StarfallTheme.Spacing.sm)
        .background(RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight).fill(cardFill))
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(cardBorder, lineWidth: cardBorderWidth)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelectCard)
    }

    private var hullGaugesGrid: some View {
        HStack(spacing: StarfallTheme.Spacing.md) {
            VStack(spacing: 4) {
                StarportSegmentedGaugeBar(label: "SPD", valueText: speedText, ratio: Double(hull.flightSpec.maxSpeed) / 310.0, segments: 8, tone: .steel)
                StarportSegmentedGaugeBar(label: "SHD", valueText: shieldText, ratio: Double(hull.baseShieldHP) / 320.0, segments: 8, tone: .nominal)
            }
            VStack(spacing: 4) {
                StarportSegmentedGaugeBar(label: "CRG", valueText: cargoText, ratio: Double(hull.cargoCapacity) / 100.0, segments: 8, tone: .caution)
                StarportSegmentedGaugeBar(label: "TRC", valueText: tractorText, ratio: hull.tractorRangeMetres / 260.0, segments: 8, tone: .steel)
            }
        }
    }
}

private struct OutfittingSlotSpec: Identifiable, Sendable {
    let id: String
    let moduleKind: String
    let title: String
    let detail: String
    let costCR: Int
}

struct OutfittingWorkshopPane: View {
    @ObservedObject var commander: CommanderProfile
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    let onFocusPane: () -> Void

    private static let slots: [OutfittingSlotSpec] = [
        OutfittingSlotSpec(id: "slot_drive", moduleKind: "FSD", title: "TACHYON DRIVE // JUMP RANGE", detail: "Extends single-jump transit corridor envelope", costCR: 18_000),
        OutfittingSlotSpec(id: "slot_shield", moduleKind: "SHIELD", title: "RAPID-CYCLE SHIELD GENERATOR", detail: "Boosts barrier capacity & post-hit recharge rate", costCR: 15_000),
        OutfittingSlotSpec(id: "slot_thrust", moduleKind: "THRUSTER", title: "PRECISION VECTOR THRUSTERS", detail: "Increases cruise velocity, boost impulse & turn authority", costCR: 16_000),
        OutfittingSlotSpec(id: "slot_weapon", moduleKind: "WEAPON", title: "HIGH-OUTPUT GIMBAL WEAPON ARRAY", detail: "Increases pulse laser & kinetic cannon output", costCR: 20_000)
    ]

    private func grade(for kind: String) -> Int {
        switch kind {
        case "FSD": return commander.data.fsdGrade
        case "SHIELD": return commander.data.shieldGrade
        case "THRUSTER": return commander.data.thrusterGrade
        default: return commander.data.weaponGrade
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            StarportSectionAccentBanner(
                code: "FIT // OUTFITTING",
                detail: "CORE INTERNALS & HARDPOINTS — \(commander.activeHull.name.uppercased())",
                tone: .steel
            )

            derivedSpecsStrip

            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.sm) {
                    ForEach(Array(Self.slots.enumerated()), id: \.element.id) { index, slot in
                        let currentGrade = grade(for: slot.moduleKind)
                        let tierCost = commander.outfittingUpgradeCost(kind: slot.moduleKind, currentGrade: currentGrade)
                        OutfittingUpgradeRow(
                            title: slot.title,
                            detail: slot.detail,
                            currentGrade: currentGrade,
                            costCR: tierCost,
                            canAfford: commander.data.credits >= tierCost,
                            isFocused: isPaneFocused && focusedRowIndex == index,
                            onSelect: {
                                onFocusPane()
                                focusedRowIndex = index
                            },
                            onUpgrade: {
                                onFocusPane()
                                focusedRowIndex = index
                                if commander.upgradeModule(kind: slot.moduleKind, costCR: tierCost) {
                                    CockpitAudioManager.shared.playUIConfirm()
                                } else {
                                    CockpitAudioManager.shared.playUICancel()
                                }
                            }
                        )
                    }
                }
            }
        }
    }

    private var derivedSpecsStrip: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            StarfallTelemetryReadout(label: "JUMP", value: String(format: "%.1f", commander.jumpRangeLY), unit: "LY", tone: .steel, isCompact: true)
            StarfallTelemetryReadout(label: "SHIELD", value: String(format: "x%.2f", commander.shieldBonusMultiplier), tone: .nominal, isCompact: true)
            StarfallTelemetryReadout(label: "THRUST", value: String(format: "x%.2f", commander.thrusterBonusMultiplier), tone: .steel, isCompact: true)
            StarfallTelemetryReadout(label: "WEAPONS", value: String(format: "x%.2f", commander.weaponBonusMultiplier), tone: .caution, isCompact: true)
        }
    }
}

private struct OutfittingUpgradeRow: View {
    let title: String
    let detail: String
    let currentGrade: Int
    let costCR: Int
    let canAfford: Bool
    let isFocused: Bool
    let onSelect: () -> Void
    let onUpgrade: () -> Void

    private var isMaxed: Bool { currentGrade >= 4 }

    private var classLabel: String {
        switch currentGrade {
        case 1: return "CLASS D // STOCK"
        case 2: return "CLASS C // ENHANCED"
        case 3: return "CLASS B // NAVAL SPEC"
        default: return "CLASS A // MAX GRADE"
        }
    }

    private var rowTone: StarfallTone {
        if isMaxed { return .nominal }
        return canAfford ? .steel : .neutral
    }

    private var buttonTitle: String {
        isMaxed ? "MAX CLASS A" : "UPGRADE \(costCR.formatted(.number)) CR"
    }

    var body: some View {
        StarfallTacticalRow(
            title: title,
            subtitle: "\(classLabel) — \(detail)",
            tone: rowTone,
            isSelected: isMaxed,
            isFocused: isFocused
        ) {
            HStack(spacing: StarfallTheme.Spacing.md) {
                OutfittingTierPipBar(currentGrade: currentGrade)
                StarfallTerminalButton(
                    title: buttonTitle,
                    tone: isMaxed ? .nominal : .caution,
                    isFocused: isFocused && !isMaxed,
                    isDisabled: isMaxed,
                    action: onUpgrade
                )
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}

private struct CodexEntryItem: Identifiable, Sendable {
    let id: String
    let code: String
    let category: String
    let title: String
    let bodyText: String
    let artworkName: String
    let tone: StarfallTone
}

struct CodexAndHandbookPane: View {
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    let onFocusPane: () -> Void

    private static let entries: [CodexEntryItem] = [
        CodexEntryItem(
            id: "guide_flight",
            code: "DOC-01",
            category: "PILOT'S HANDBOOK // FLIGHT & DOGFIGHTING",
            title: "OPTIMAL TURN BAND & REACTOR PIPS (SYS / ENG / WEP)",
            bodyText: "Keep your throttle inside the Optimal Turn Band (40%–65%) during dogfights for a +35% pitch and yaw turn-rate boost. Use D-Pad (or touch SYS/ENG/WEP controls) to route reactor power: 4 Pips to SYS cuts incoming shield damage by 52% and speeds shield regen; 4 Pips to ENG maximizes cruise speed and boost recharge; 4 Pips to WEP sustains continuous Pulse Laser and Multi-Cannon fire.",
            artworkName: "art_ship_viper",
            tone: .steel
        ),
        CodexEntryItem(
            id: "guide_overview",
            code: "DOC-02",
            category: "PILOT'S HANDBOOK // TACTICAL CONTACT TABLE",
            title: "OPERATING THE COLLAPSIBLE SENSOR CONTACT OVERVIEW",
            bodyText: "Select any contact in the top-right Tactical Contact Table (Hostiles, Mineable Asteroids, Ore Canisters, Stations, or Signal Sources) and engage APPROACH or ORBIT 500M for hands-free flight assist. Moving the flight stick at any time immediately restores manual attitude authority.",
            artworkName: "art_ship_cobra",
            tone: .steel
        ),
        CodexEntryItem(
            id: "guide_mining",
            code: "DOC-03",
            category: "PILOT'S HANDBOOK // ASTEROID MINING & SALVAGE",
            title: "THERMAL LASER EXTRACTION & MAGNETIC TRACTOR SCOOP",
            bodyText: "Engage In-System Cruise to Asteroid Belt Alpha or a Crystalline Anomaly and fire Pulse Lasers at mineral-rich asteroids (Titanium, Core Crystal Ore, or Deep-Veined Opals). At 50% and 0% rock integrity, 3D Ore Canisters fracture into space. Close within 130m–260m (or select TRACTOR on the Tactical Contact Table) to beam canisters aboard.",
            artworkName: "art_ship_atlas",
            tone: .nominal
        ),
        CodexEntryItem(
            id: "lore_sol",
            code: "DSP-04",
            category: "STARFALL DISPATCH // 3312 SOL CORRIDOR",
            title: "THE SOL CORRIDOR & GAGARIN GATEWAY",
            bodyText: "Following the activation of the first Tachyon Phase Transit corridors, humanity expanded across the 20-light-year Solar Neighbourhood. Gagarin Gateway in high Earth orbit serves as the primary High-Tech logistics ring and docking aperture for independent Commanders licensed by the Pilots' Guild.",
            artworkName: "art_starport_concourse",
            tone: .caution
        ),
        CodexEntryItem(
            id: "lore_forsaken",
            code: "DSP-05",
            category: "STARFALL DISPATCH // FRONTIER TELEMETRY",
            title: "THE FORSAKEN RELAY INCIDENT & ROGUE DRONE SWARMS",
            bodyText: "Deep-space telemetry relays across Barnard's Star, Wolf 359, and Sol have gone dark following raids by autonomous 'Vortex' aggressor wings. Salvage crews recovering Ancient Salvage Cores from shattered relay hulks report encrypted navigational beacons pointing toward uncharted sectors.",
            artworkName: "art_codex_hyperdrive",
            tone: .alert
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            StarportSectionAccentBanner(
                code: "LOG // DISPATCH",
                detail: "PILOT'S HANDBOOK & SYSTEM TELEMETRY DISPATCHES",
                tone: .steel
            )

            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.sm) {
                    ForEach(Array(Self.entries.enumerated()), id: \.element.id) { index, entry in
                        CodexEntryCardView(
                            entry: entry,
                            isFocused: isPaneFocused && focusedRowIndex == index,
                            onSelect: {
                                onFocusPane()
                                focusedRowIndex = index
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct CodexEntryCardView: View {
    let entry: CodexEntryItem
    let isFocused: Bool
    let onSelect: () -> Void

    private var cardFill: Color { isFocused ? StarfallTheme.Colors.panelElevated : StarfallTheme.Colors.panelInset }
    private var cardBorder: Color { isFocused ? StarfallTheme.Colors.focusRing : StarfallTheme.Colors.hairline }
    private var cardBorderWidth: CGFloat { isFocused ? StarfallTheme.Border.emphasis : StarfallTheme.Border.standard }

    var body: some View {
        HStack(alignment: .top, spacing: StarfallTheme.Spacing.md) {
            HangarBayArtworkFrame(
                assetName: entry.artworkName,
                bayCode: entry.code,
                tone: entry.tone,
                isFocused: isFocused,
                height: 98
            )
            .frame(width: 156)

            VStack(alignment: .leading, spacing: StarfallTheme.Spacing.xxs) {
                StarfallStatusPip(label: entry.category, tone: entry.tone, isActive: true, isFilled: true)
                Text(entry.title)
                    .font(StarfallTheme.Typography.stencilHeader)
                    .tracking(0.6)
                    .foregroundStyle(StarfallTheme.Colors.inkPrimary)
                Text(entry.bodyText)
                    .font(StarfallTheme.Typography.body)
                    .foregroundStyle(StarfallTheme.Colors.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(StarfallTheme.Spacing.sm)
        .background(RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight).fill(cardFill))
        .overlay {
            RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                .strokeBorder(cardBorder, lineWidth: cardBorderWidth)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}
