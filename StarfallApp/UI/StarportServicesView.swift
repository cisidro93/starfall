import SwiftUI
import StarfallGalaxy

enum StarportServiceTab: String, CaseIterable, Identifiable {
    case commodities = "COMMODITIES"
    case missions = "MISSION BOARD"
    case shipyard = "SHIPYARD"
    case outfitting = "OUTFITTING"
    case codex = "CODEX & LORE"

    var id: String { rawValue }
}

struct StarportServicesView: View {
    @ObservedObject var commander: CommanderProfile
    @ObservedObject var navManager: NavigationWaypointManager
    let onShipChanged: (ShipHullCatalogItem) -> Void
    let onRepairAndRefuel: () -> Void
    let onLaunchShip: () -> Void

    @State private var selectedTab: StarportServiceTab = .commodities

    private var marketItems: [StationMarketListing] {
        let seed = abs(navManager.primaryStationName.hashValue % 997)
        return commander.marketListings(for: navManager.primaryEconomy, stationSeed: seed)
    }

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.04, blue: 0.06)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                StarportHeaderBar(
                    stationName: navManager.primaryStationName,
                    systemName: navManager.currentSystem.name,
                    economyName: navManager.primaryEconomy.rawValue,
                    securityText: navManager.primarySecurityText,
                    credits: commander.data.credits,
                    selectedTab: $selectedTab,
                    onLaunchShip: onLaunchShip
                )

                HStack(spacing: 14) {
                    StarportLeftHangarColumn(
                        commander: commander,
                        onRepairAndRefuel: onRepairAndRefuel,
                        onLaunchShip: onLaunchShip
                    )
                    .frame(width: 310)

                    StarportRightMainPane(
                        selectedTab: selectedTab,
                        commander: commander,
                        listings: marketItems,
                        onShipChanged: onShipChanged
                    )
                }
            }
            .padding(18)
        }
    }
}

private struct StarportHeaderBar: View {
    let stationName: String
    let systemName: String
    let economyName: String
    let securityText: String
    let credits: Int
    @Binding var selectedTab: StarportServiceTab
    let onLaunchShip: () -> Void

    private var subText: String {
        "\(systemName.uppercased()) (\(securityText)) • \(economyName.uppercased()) ECONOMY"
    }

    private var creditsText: String {
        "\(credits) CR"
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("STARPORT SERVICES — \(stationName.uppercased())")
                    .font(.system(size: 17, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.orange)
                Text(subText)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.cyan)
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(StarportServiceTab.allCases) { tab in
                    StarportTabButton(
                        title: tab.rawValue,
                        isSelected: selectedTab == tab,
                        action: { selectedTab = tab }
                    )
                }
            }

            Spacer()

            Text(creditsText)
                .font(.system(size: 16, weight: .heavy, design: .monospaced))
                .foregroundStyle(.yellow)

            Button(action: onLaunchShip) {
                Text("LAUNCH")
                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.orange.opacity(0.30))
                    .foregroundStyle(.orange)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.orange, lineWidth: 1.5)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.85))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(0.60), lineWidth: 1.4)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct StarportTabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    private var bgColor: Color {
        isSelected ? Color.cyan.opacity(0.25) : Color.white.opacity(0.06)
    }

    private var fgColor: Color {
        isSelected ? .cyan : .secondary
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(bgColor)
                .foregroundStyle(fgColor)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }
}

private struct StarportLeftHangarColumn: View {
    @ObservedObject var commander: CommanderProfile
    let onRepairAndRefuel: () -> Void
    let onLaunchShip: () -> Void

    private var bountyBtnTitle: String {
        "REDEEM BOUNTIES (+\(commander.data.unclaimedBountiesCR) CR)"
    }

    private var hasBounties: Bool {
        commander.data.unclaimedBountiesCR > 0
    }

    private var bountyColor: Color {
        hasBounties ? .green : .secondary
    }

    private var cargoStatusText: String {
        "\(commander.cargoUsedTons) / \(commander.data.cargoCapacity) T"
    }

    private var jumpRangeText: String {
        String(format: "%.1f LY", commander.jumpRangeLY)
    }

    private var tractorRangeText: String {
        String(format: "%.0f m", commander.tractorRangeMetres)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                Image(commander.activeHull.artworkAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 112)
                    .clipped()
                    .overlay(
                        LinearGradient(
                            colors: [.clear, Color.black.opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(commander.activeHull.name.uppercased())
                        .font(.system(size: 14, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.orange)
                    Text(commander.activeHull.roleTitle.uppercased())
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.cyan)
                }
                .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.orange.opacity(0.55), lineWidth: 1.2)
            )

            Text("COMMANDER & ACTIVE HULL")
                .font(.system(size: 15, weight: .heavy, design: .monospaced))
                .foregroundStyle(.orange)

            CommanderStatLine(label: "PILOT", value: commander.data.commanderName, color: .cyan)
            CommanderStatLine(label: "ACTIVE SHIP", value: commander.activeHull.name, color: .orange)
            CommanderStatLine(label: "BALANCE", value: "\(commander.data.credits) CR", color: .yellow)
            CommanderStatLine(label: "COMBAT RANK", value: commander.combatRankTitle, color: .orange)
            CommanderStatLine(label: "TRADE RANK", value: commander.tradeRankTitle, color: .mint)
            CommanderStatLine(label: "EXPLORER", value: commander.explorerRankTitle, color: .cyan)
            CommanderStatLine(label: "CARGO HOLD", value: cargoStatusText, color: .white)
            CommanderStatLine(label: "TRACTOR BEAM", value: tractorRangeText, color: .mint)
            CommanderStatLine(label: "FSD RANGE", value: jumpRangeText, color: .cyan)

            Divider()
                .overlay(Color.orange.opacity(0.35))

            Text("STATION CONTACTS")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            Button(action: onRepairAndRefuel) {
                Text("REFUEL & REPAIR HULL (FREE)")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(Color.cyan.opacity(0.22))
                    .foregroundStyle(.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            Button {
                _ = commander.redeemBounties()
            } label: {
                Text(bountyBtnTitle)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(bountyColor.opacity(0.22))
                    .foregroundStyle(bountyColor)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .disabled(!hasBounties)

            Spacer()

            Text(commander.statusBannerMessage)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(.mint)
                .lineLimit(2)

            Button(action: onLaunchShip) {
                Text("UNDOCK & LAUNCH TO ORBIT")
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.orange.opacity(0.28))
                    .foregroundStyle(.orange)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.orange, lineWidth: 1.5)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(14)
        .background(Color.black.opacity(0.82))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(0.55), lineWidth: 1.3)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

private struct CommanderStatLine: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
    }
}

private struct StarportRightMainPane: View {
    let selectedTab: StarportServiceTab
    @ObservedObject var commander: CommanderProfile
    let listings: [StationMarketListing]
    let onShipChanged: (ShipHullCatalogItem) -> Void

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.black.opacity(0.82))
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.cyan.opacity(0.45), lineWidth: 1.3)

            switch selectedTab {
            case .commodities:
                CommoditiesMarketPane(commander: commander, listings: listings)
            case .missions:
                MissionBoardPane(commander: commander)
            case .shipyard:
                ShipyardCatalogPane(commander: commander, onShipChanged: onShipChanged)
            case .outfitting:
                OutfittingWorkshopPane(commander: commander)
            case .codex:
                CodexAndHandbookPane()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
