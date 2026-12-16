import SwiftUI

struct ShipyardCatalogPane: View {
    @ObservedObject var commander: CommanderProfile
    let onShipChanged: (ShipHullCatalogItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("STARPORT SHIPYARD — 5 SPECIALIZED HULLS (OWNED SHIPS STORED IN HANGAR)")
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(CommanderProfile.shipyardCatalog) { hull in
                        ShipyardHullCardView(
                            hull: hull,
                            isActive: commander.activeHull.id == hull.id,
                            isOwned: commander.isHullOwned(hull.id),
                            onSelect: {
                                if commander.buyOrActivateShip(hull) {
                                    onShipChanged(hull)
                                }
                            }
                        )
                    }
                }
            }
        }
        .padding(14)
    }
}

private struct ShipyardHullCardView: View {
    let hull: ShipHullCatalogItem
    let isActive: Bool
    let isOwned: Bool
    let onSelect: () -> Void

    private var specsLine: String {
        let spd = Int(hull.flightSpec.maxSpeed)
        let bst = Int(hull.flightSpec.boostSpeed)
        let shd = Int(hull.baseShieldHP)
        let trc = Int(hull.tractorRangeMetres)
        return "SPEED \(spd)/\(bst) m/s • SHIELD \(shd) • CARGO \(hull.cargoCapacity)T • TRACTOR \(trc)m • MINING \(hull.miningYieldBonus)x"
    }

    private var btnTitle: String {
        if isActive { return "ACTIVE SHIP" }
        if isOwned { return "BOARD SHIP" }
        return "BUY (\(hull.priceCR) CR)"
    }

    private var btnBgColor: Color {
        if isActive { return Color.cyan.opacity(0.24) }
        if isOwned { return Color.green.opacity(0.26) }
        return Color.orange.opacity(0.26)
    }

    private var btnFgColor: Color {
        if isActive { return .cyan }
        if isOwned { return .green }
        return .orange
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(hull.artworkAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: 132, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(btnFgColor.opacity(0.65), lineWidth: 1.3)
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(hull.name.uppercased())
                        .font(.system(size: 16, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(hull.roleTitle.uppercased())
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(.cyan)
                }
                Text(hull.summary)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(specsLine)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.orange)
            }

            Spacer()

            Button(action: onSelect) {
                Text(btnTitle)
                    .font(.system(size: 14, weight: .heavy, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(btnBgColor)
                    .foregroundStyle(btnFgColor)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .disabled(isActive)
        }
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct OutfittingWorkshopPane: View {
    @ObservedObject var commander: CommanderProfile

    private var headerText: String {
        "SHIP OUTFITTING WORKSHOP — \(commander.activeHull.name.uppercased())"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(headerText)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            OutfittingUpgradeRow(
                title: "FRAME SHIFT DRIVE (JUMP RANGE)",
                currentGrade: commander.data.fsdGrade,
                costCR: 18_000,
                onUpgrade: { commander.upgradeModule(kind: "FSD", costCR: 18_000) }
            )
            OutfittingUpgradeRow(
                title: "BI-WEAVE SHIELD GENERATOR",
                currentGrade: commander.data.shieldGrade,
                costCR: 15_000,
                onUpgrade: { commander.upgradeModule(kind: "SHIELD", costCR: 15_000) }
            )
            OutfittingUpgradeRow(
                title: "A-RATED VECTOR THRUSTERS",
                currentGrade: commander.data.thrusterGrade,
                costCR: 16_000,
                onUpgrade: { commander.upgradeModule(kind: "THRUSTER", costCR: 16_000) }
            )
            OutfittingUpgradeRow(
                title: "OVERCHARGED GIMBAL WEAPON ARRAY",
                currentGrade: commander.data.weaponGrade,
                costCR: 20_000,
                onUpgrade: { commander.upgradeModule(kind: "WEAPON", costCR: 20_000) }
            )
            Spacer()
        }
        .padding(14)
    }
}

private struct OutfittingUpgradeRow: View {
    let title: String
    let currentGrade: Int
    let costCR: Int
    let onUpgrade: () -> Void

    private var classLetter: String {
        switch currentGrade {
        case 1: return "CLASS D (STOCK)"
        case 2: return "CLASS C"
        case 3: return "CLASS B"
        default: return "CLASS A (MAX)"
        }
    }

    private var isMaxed: Bool {
        currentGrade >= 4
    }

    private var btnTitle: String {
        isMaxed ? "MAX CLASS A" : "UPGRADE (\(costCR) CR)"
    }

    private var btnBgColor: Color {
        isMaxed ? Color.white.opacity(0.08) : Color.orange.opacity(0.26)
    }

    private var btnFgColor: Color {
        isMaxed ? .secondary : .orange
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                Text("INSTALLED: \(classLetter)")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.cyan)
            }
            Spacer()
            Button(action: onUpgrade) {
                Text(btnTitle)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(btnBgColor)
                    .foregroundStyle(btnFgColor)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .disabled(isMaxed)
        }
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct CodexEntryItem: Identifiable {
    let id: String
    let category: String
    let title: String
    let bodyText: String
    let artworkName: String
}

struct CodexAndHandbookPane: View {
    private static let entries: [CodexEntryItem] = [
        CodexEntryItem(
            id: "guide_flight",
            category: "PILOT'S HANDBOOK • FLIGHT & DOGFIGHTING",
            title: "BLUE-ZONE AGILITY & POWER DISTRIBUTOR PIPS (SYS / ENG / WEP)",
            bodyText: "Keep your throttle inside the glowing cyan Blue Zone (40%–65%) during dogfights for a +35% pitch and yaw turn-rate boost. Use D-Pad (or touch SYS/ENG/WEP buttons) to route reactor power: 4 Pips to SYS cuts incoming shield damage by 52% and speeds shield regen; 4 Pips to ENG maximizes cruise speed and boost recharge; 4 Pips to WEP keeps your Pulse Lasers and Multi-Cannons firing continuously.",
            artworkName: "art_ship_viper"
        ),
        CodexEntryItem(
            id: "guide_overview",
            category: "PILOT'S HANDBOOK • EVE TACTICAL OVERVIEW",
            title: "USING THE COLLAPSIBLE RIGHT-HAND TACTICAL OVERVIEW",
            bodyText: "Tap any contact in the top-right EVE Overview list (Pirates, Mineable Asteroids, Ore Canisters, Stations, or Signal Sources) and tap APPROACH or ORBIT 500M to engage hands-free flight assist. Touching the flight stick at any time immediately returns you to manual control.",
            artworkName: "art_ship_cobra"
        ),
        CodexEntryItem(
            id: "guide_mining",
            category: "PILOT'S HANDBOOK • ASTEROID MINING & SALVAGE",
            title: "THERMAL LASER MINING & MAGNETIC TRACTOR SCOOP",
            bodyText: "Supercruise to Asteroid Belt Alpha or a Crystalline Anomaly and fire your Pulse Lasers at mineral-rich asteroids (Titanium, Core Crystal, or Void Opals). At 50% and 0% rock integrity, glowing 3D Ore Canisters fracture into space. Fly within 130m–260m (or tap TRACTOR on the Overview) to beam canisters into your hold.",
            artworkName: "art_ship_atlas"
        ),
        CodexEntryItem(
            id: "lore_sol",
            category: "GALNET ARCHIVE • 3312 HUMAN BUBBLE",
            title: "THE SOL CORRIDOR & GAGARIN GATEWAY",
            bodyText: "Following the activation of the first Frame Shift Witch-Space conduits, humanity expanded across the 20-light-year Solar Neighbourhood. Gagarin Gateway in high Earth orbit serves as the primary High-Tech logistics ring for independent Commanders licensed by the Pilots' Guild.",
            artworkName: "art_starport_concourse"
        ),
        CodexEntryItem(
            id: "lore_forsaken",
            category: "GALNET ARCHIVE • FRONTIER MYSTERIES",
            title: "THE FORSAKEN RELAY INCIDENT & ROGUE DRONE SWARMS",
            bodyText: "Deep-space telemetry relays across Barnard's Star, Wolf 359, and Sol have gone dark following raids by autonomous 'Vortex' aggressor wings. Salvage crews recovering Ancient Salvage Cores from shattered relay hulks report encrypted navigational beacons pointing toward uncharted sectors.",
            artworkName: "art_codex_hyperdrive"
        )
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("COMMANDER'S CODEX, PILOT'S HANDBOOK & GALNET ARCHIVES")
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .foregroundStyle(.orange)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Self.entries) { entry in
                        CodexEntryCardView(entry: entry)
                    }
                }
            }
        }
        .padding(14)
    }
}

private struct CodexEntryCardView: View {
    let entry: CodexEntryItem

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(entry.artworkName)
                .resizable()
                .scaledToFill()
                .frame(width: 148, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(Color.cyan.opacity(0.55), lineWidth: 1.2)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.category)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(.cyan)
                Text(entry.title)
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.orange)
                Text(entry.bodyText)
                    .font(.system(size: 14, weight: .regular, design: .monospaced))
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
