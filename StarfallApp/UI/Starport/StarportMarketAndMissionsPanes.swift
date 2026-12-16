import SwiftUI

struct CommoditiesMarketPane: View {
    @ObservedObject var commander: CommanderProfile
    let listings: [StationMarketListing]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("COMMODITIES EXCHANGE • SELL MINED ORE, SALVAGE CORES & TRADE GOODS")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(listings) { item in
                        CommodityRowView(
                            listing: item,
                            inHold: commander.data.cargoHold[item.id, default: 0],
                            onBuy: { commander.buyCommodity(item) },
                            onSell: { commander.sellCommodity(item) }
                        )
                    }
                }
            }
        }
        .padding(14)
    }
}

private struct CommodityRowView: View {
    let listing: StationMarketListing
    let inHold: Int
    let onBuy: () -> Void
    let onSell: () -> Void

    private var tagColor: Color {
        if listing.supplyTag.contains("CHEAP") { return .green }
        if listing.supplyTag.contains("HIGH") { return .cyan }
        return .secondary
    }

    private var sellBgColor: Color {
        inHold > 0 ? Color.green.opacity(0.26) : Color.white.opacity(0.06)
    }

    private var sellFgColor: Color {
        inHold > 0 ? .green : .secondary
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(listing.commodity.name.uppercased())
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Text("\(listing.commodity.category) • \(listing.supplyTag)")
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(tagColor)
                Text(listing.commodity.exportHintText)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("HOLD: \(inHold) T")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.cyan)
                .frame(width: 95, alignment: .trailing)

            Button(action: onBuy) {
                Text("BUY \(listing.buyPriceCR) CR")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.24))
                    .foregroundStyle(.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            Button(action: onSell) {
                Text("SELL \(listing.sellPriceCR) CR")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(sellBgColor)
                    .foregroundStyle(sellFgColor)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .disabled(inHold == 0)
        }
        .padding(10)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct MissionBoardPane: View {
    @ObservedObject var commander: CommanderProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("OPERATIONS BOARD — BOUNTY, ASTEROID MINING & SALVAGE CONTRACTS")
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            ForEach(commander.data.activeMissions) { mission in
                MissionContractCardView(
                    mission: mission,
                    onClaim: { commander.claimCompletedMission(mission.id) }
                )
            }
            Spacer()
        }
        .padding(14)
    }
}

private struct MissionContractCardView: View {
    let mission: SoloContractMission
    let onClaim: () -> Void

    private var progressText: String {
        "\(mission.kind.rawValue) • PROGRESS: \(mission.currentKills) / \(mission.requiredKills) • REWARD: \(mission.rewardCR) CR"
    }

    private var btnColor: Color {
        mission.isCompleted ? .green : .secondary
    }

    private var btnTitle: String {
        mission.isCompleted ? "CLAIM +\(mission.rewardCR) CR" : "IN PROGRESS"
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(mission.title)
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.cyan)
                Text(mission.description)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(progressText)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.orange)
            }
            Spacer()
            Button(action: onClaim) {
                Text(btnTitle)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(btnColor.opacity(0.24))
                    .foregroundStyle(btnColor)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .disabled(!mission.isCompleted)
        }
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
