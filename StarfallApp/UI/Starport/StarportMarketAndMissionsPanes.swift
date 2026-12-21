import SwiftUI

struct CommoditiesMarketPane: View {
    @ObservedObject var commander: CommanderProfile
    let listings: [StationMarketListing]
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    @Binding var focusedSubAction: Int
    let onFocusPane: () -> Void

    @State private var tradeQuantity: Int = 1

    private var freeCargoTons: Int {
        max(0, commander.data.cargoCapacity - commander.cargoUsedTons)
    }

    private var cargoRatio: Double {
        guard commander.data.cargoCapacity > 0 else { return 0 }
        return Double(commander.cargoUsedTons) / Double(commander.data.cargoCapacity)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            StarportSectionAccentBanner(
                code: "MKT // EXCHANGE",
                detail: "MINED ORE, SALVAGE CORES & REGIONAL TRADE GOODS",
                tone: .steel
            )

            marketTelemetryStrip
            tradeQuantityStrip

            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.xs) {
                    ForEach(Array(listings.enumerated()), id: \.element.id) { index, item in
                        let rowFocused = isPaneFocused && focusedRowIndex == index
                        CommodityRowView(
                            listing: item,
                            inHold: commander.data.cargoHold[item.id, default: 0],
                            quantityLabel: tradeQuantity >= 999 ? "ALL" : "\(tradeQuantity)T",
                            isFocused: rowFocused,
                            isBuyFocused: rowFocused && focusedSubAction == 0,
                            isSellFocused: rowFocused && focusedSubAction == 1,
                            onSelectRow: {
                                onFocusPane()
                                focusedRowIndex = index
                            },
                            onBuy: {
                                onFocusPane()
                                focusedRowIndex = index
                                focusedSubAction = 0
                                if commander.buyCommodity(item, quantity: tradeQuantity) { CockpitAudioManager.shared.playUIConfirm() }
                                else { CockpitAudioManager.shared.playUICancel() }
                            },
                            onSell: {
                                onFocusPane()
                                focusedRowIndex = index
                                focusedSubAction = 1
                                if commander.sellCommodity(item, quantity: tradeQuantity) { CockpitAudioManager.shared.playUIConfirm() }
                                else { CockpitAudioManager.shared.playUICancel() }
                            }
                        )
                    }
                }
            }
        }
    }

    private var tradeQuantityStrip: some View {
        HStack(spacing: StarfallTheme.Spacing.xs) {
            Text("BATCH SIZE")
                .font(StarfallTheme.Typography.label)
                .foregroundStyle(StarfallTheme.Colors.inkSecondary)
            ForEach([(1, "1T"), (10, "10T"), (999, "ALL")], id: \.0) { qty, label in
                StarfallTerminalButton(
                    title: label,
                    tone: tradeQuantity == qty ? .steel : .neutral,
                    isSelected: tradeQuantity == qty,
                    action: {
                        tradeQuantity = qty
                        CockpitAudioManager.shared.playUINavTick()
                    }
                )
            }
            Spacer(minLength: 0)
        }
    }

    private var marketTelemetryStrip: some View {
        HStack(spacing: StarfallTheme.Spacing.sm) {
            StarfallTelemetryReadout(
                label: "HOLD",
                value: "\(commander.cargoUsedTons)/\(commander.data.cargoCapacity)",
                unit: "T",
                tone: freeCargoTons == 0 ? .caution : .steel,
                isCompact: true
            )
            StarfallTelemetryReadout(
                label: "FREE BAY",
                value: "\(freeCargoTons)",
                unit: "T",
                tone: freeCargoTons == 0 ? .alert : .nominal,
                isCompact: true
            )
            StarportSegmentedGaugeBar(
                label: "LOAD",
                valueText: "\(Int((cargoRatio * 100.0).rounded()))%",
                ratio: cargoRatio,
                segments: 10,
                tone: freeCargoTons == 0 ? .caution : .steel
            )
            .padding(.horizontal, StarfallTheme.Spacing.sm)
            .padding(.vertical, StarfallTheme.Spacing.xs)
            .background(StarfallTheme.Colors.panelInset)
            .overlay {
                RoundedRectangle(cornerRadius: StarfallTheme.Radius.tight)
                    .strokeBorder(StarfallTheme.Colors.hairline, lineWidth: StarfallTheme.Border.thin)
            }
        }
    }
}

private struct CommodityRowView: View {
    let listing: StationMarketListing
    let inHold: Int
    let quantityLabel: String
    let isFocused: Bool
    let isBuyFocused: Bool
    let isSellFocused: Bool
    let onSelectRow: () -> Void
    let onBuy: () -> Void
    let onSell: () -> Void

    private var marketTone: StarfallTone {
        if listing.supplyTag.contains("CHEAP") { return .nominal }
        if listing.supplyTag.contains("HIGH") { return .steel }
        return .neutral
    }

    private var marketStatusLabel: String {
        if listing.supplyTag.contains("CHEAP") { return "HIGH SUPPLY" }
        if listing.supplyTag.contains("HIGH") { return "HIGH DEMAND" }
        return "BALANCED"
    }

    private var holdBadgeText: String {
        String(format: "%02d T", inHold)
    }

    var body: some View {
        StarfallTacticalRow(
            title: listing.commodity.name.uppercased(),
            subtitle: listing.commodity.exportHintText,
            tone: marketTone,
            isSelected: inHold > 0,
            isFocused: isFocused
        ) {
            HStack(spacing: StarfallTheme.Spacing.sm) {
                VStack(alignment: .trailing, spacing: 2) {
                    StarfallStatusPip(label: marketStatusLabel, tone: marketTone, isActive: true, isFilled: true)
                    Text("HOLD: \(holdBadgeText)")
                        .font(StarfallTheme.Typography.telemetryValue)
                        .foregroundStyle(inHold > 0 ? StarfallTheme.Colors.inkPrimary : StarfallTheme.Colors.inkMuted)
                }
                .frame(minWidth: 132, alignment: .trailing)

                StarfallTerminalButton(
                    title: "BUY \(quantityLabel) @ \(listing.buyPriceCR.formatted(.number))",
                    tone: .steel,
                    isFocused: isBuyFocused,
                    action: onBuy
                )

                StarfallTerminalButton(
                    title: "SELL \(quantityLabel) @ \(listing.sellPriceCR.formatted(.number))",
                    tone: inHold > 0 ? .nominal : .neutral,
                    isFocused: isSellFocused,
                    isDisabled: inHold == 0,
                    action: onSell
                )
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelectRow)
    }
}

struct MissionBoardPane: View {
    @ObservedObject var commander: CommanderProfile
    let isPaneFocused: Bool
    @Binding var focusedRowIndex: Int
    let onFocusPane: () -> Void

    private var completedCount: Int {
        commander.data.activeMissions.filter(\.isCompleted).count
    }

    private var totalPotentialCR: Int {
        commander.data.activeMissions.reduce(0) { $0 + $1.rewardCR }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: StarfallTheme.Spacing.sm) {
            StarportSectionAccentBanner(
                code: "OPS // CONTRACTS",
                detail: "BOUNTY SWEEPS, BELT EXTRACTION & WRECKAGE SALVAGE",
                tone: .caution
            )

            HStack(spacing: StarfallTheme.Spacing.sm) {
                StarfallTelemetryReadout(
                    label: "ACTIVE",
                    value: "\(commander.data.activeMissions.count)",
                    tone: .steel,
                    isCompact: true
                )
                StarfallTelemetryReadout(
                    label: "READY",
                    value: "\(completedCount)",
                    tone: completedCount > 0 ? .nominal : .neutral,
                    isCompact: true
                )
                StarfallTelemetryReadout(
                    label: "PAYOUT POOL",
                    value: totalPotentialCR.formatted(.number),
                    unit: "CR",
                    tone: .caution,
                    isCompact: true
                )
            }

            ScrollView {
                VStack(spacing: StarfallTheme.Spacing.sm) {
                    ForEach(Array(commander.data.activeMissions.enumerated()), id: \.element.id) { index, mission in
                        MissionContractCardView(
                            mission: mission,
                            isFocused: isPaneFocused && focusedRowIndex == index,
                            onSelect: {
                                onFocusPane()
                                focusedRowIndex = index
                            },
                            onClaim: {
                                onFocusPane()
                                focusedRowIndex = index
                                if commander.claimCompletedMission(mission.id) { CockpitAudioManager.shared.playUIConfirm() }
                                else { CockpitAudioManager.shared.playUICancel() }
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct MissionContractCardView: View {
    let mission: SoloContractMission
    let isFocused: Bool
    let onSelect: () -> Void
    let onClaim: () -> Void

    private var contractTone: StarfallTone {
        if mission.isCompleted { return .nominal }
        switch mission.kind {
        case .bounty, .bossHunt: return .alert
        case .mining: return .caution
        case .salvage, .survey: return .steel
        }
    }

    private var progressRatio: Double {
        guard mission.requiredKills > 0 else { return 0 }
        return Double(mission.currentKills) / Double(mission.requiredKills)
    }

    private var progressValueText: String {
        "\(mission.currentKills) / \(mission.requiredKills)"
    }

    private var buttonTitle: String {
        mission.isCompleted ? "CLAIM \(StarportFormat.signedCredits(mission.rewardCR))" : "IN PROGRESS"
    }

    var body: some View {
        StarfallTacticalRow(
            title: mission.title.uppercased(),
            subtitle: mission.description,
            tone: contractTone,
            isSelected: mission.isCompleted,
            isFocused: isFocused
        ) {
            VStack(alignment: .trailing, spacing: StarfallTheme.Spacing.xs) {
                HStack(spacing: StarfallTheme.Spacing.sm) {
                    StarfallStatusPip(label: mission.kind.rawValue, tone: contractTone, isActive: true, isFilled: true)
                    Text(StarportFormat.credits(mission.rewardCR))
                        .font(StarfallTheme.Typography.telemetryValue)
                        .foregroundStyle(StarfallTheme.Colors.statusCaution)
                }

                StarportSegmentedGaugeBar(
                    label: "PROG",
                    valueText: progressValueText,
                    ratio: progressRatio,
                    segments: max(2, min(8, mission.requiredKills)),
                    tone: contractTone
                )
                .frame(width: 240)

                StarfallTerminalButton(
                    title: buttonTitle,
                    tone: mission.isCompleted ? .nominal : .neutral,
                    isFocused: isFocused && mission.isCompleted,
                    isDisabled: !mission.isCompleted,
                    action: onClaim
                )
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
}
