import Foundation
import StarfallGalaxy

@MainActor
final class CommanderProfile: ObservableObject {
    @Published var data = CommanderSaveData()
    @Published var isDocked: Bool = false
    @Published var dockedStationName: String = "Gagarin Gateway"
    @Published var statusBannerMessage: String = "SYSTEMS ONLINE • OPTIMAL TURN BAND = MAX AGILITY"
    /// Non-published timer so banner countdown doesn't invalidate SwiftUI every frame.
    var statusBannerTimer: Float = 4.0

    // Live Procedural Radio Comms Ticker
    @Published var radioSender: String = "FLIGHT CONTROL"
    @Published var radioMessage: String = "Welcome to orbital space, Commander. Maintain safe speed inside the station perimeter."
    private var commsTimer: Float = 9.0
    private var commsIndex: Int = 0

    static let shipyardCatalog: [ShipHullCatalogItem] = CommanderCatalog.shipyardCatalog
    static let allCommodities: [CommodityItem] = CommanderCatalog.allCommodities

    init() {
        loadFromDisk()
        syncHullCapacity()
        if data.activeMissions.count < 3 {
            seedStarterMissions()
        }
    }

    /// Deterministic FNV-1a station hash (stable across launches unlike `String.hashValue`).
    static func stableStationSeed(_ name: String) -> Int {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return Int(hash % 997)
    }

    var activeHull: ShipHullCatalogItem {
        let id = data.currentHullID ?? "sf1v_kestrel"
        return Self.shipyardCatalog.first(where: { $0.id == id }) ?? Self.shipyardCatalog[0]
    }

    func isHullOwned(_ hullID: String) -> Bool {
        (data.ownedHullIDs ?? ["sf1v_kestrel"]).contains(hullID)
    }

    var jumpRangeLY: Double {
        let base: Double
        switch data.fsdGrade {
        case 1: base = 12.0
        case 2: base = 16.5
        case 3: base = 21.0
        default: base = 27.5
        }
        return base + activeHull.jumpRangeBonusLY
    }

    var shieldBonusMultiplier: Float {
        let hullRatio = activeHull.baseShieldHP / 100.0
        let moduleMult = 1.0 + Float(data.shieldGrade - 1) * 0.25
        return hullRatio * moduleMult
    }

    var weaponBonusMultiplier: Float {
        let moduleMult = 1.0 + Float(data.weaponGrade - 1) * 0.25
        return activeHull.weaponDamageMultiplier * moduleMult
    }

    var thrusterBonusMultiplier: Float {
        1.0 + Float(data.thrusterGrade - 1) * 0.10
    }

    var tractorRangeMetres: Double {
        activeHull.tractorRangeMetres
    }

    var cargoUsedTons: Int {
        data.cargoHold.values.reduce(0, +)
    }

    /// Tiered upgrade pricing scaled toward a rewarding 40–60h career arc.
    func outfittingUpgradeCost(kind: String, currentGrade: Int) -> Int {
        let base: Int
        switch kind {
        case "FSD": base = 32_000
        case "SHIELD": base = 28_000
        case "THRUSTER": base = 30_000
        default: base = 38_000
        }
        switch currentGrade {
        case 1: return base          // D -> C (28k–38k)
        case 2: return base * 3      // C -> B (84k–114k)
        case 3: return base * 9      // B -> A (252k–342k)
        default: return 0
        }
    }

    func grade(for kind: String) -> Int {
        switch kind {
        case "FSD": return data.fsdGrade
        case "SHIELD": return data.shieldGrade
        case "THRUSTER": return data.thrusterGrade
        default: return data.weaponGrade
        }
    }

    func serviceRepairAndRefuelCost(missingHullPercent: Float) -> Int {
        let missingFuel = max(0.0, data.maxFuelTons - data.fuelTons)
        let fuelCost = Int((missingFuel * 120.0).rounded())
        let hullCost = Int((max(0.0, missingHullPercent) * 45.0).rounded())
        return fuelCost + hullCost
    }

    var combatRankTitle: String {
        switch data.totalKills {
        case 0: return "HARMLESS"
        case 1...5: return "MOSTLY HARMLESS"
        case 6...14: return "NOVICE"
        case 15...30: return "COMPETENT"
        case 31...60: return "EXPERT"
        case 61...110: return "DANGEROUS"
        case 111...180: return "DEADLY"
        default: return "ELITE"
        }
    }

    var explorerRankTitle: String {
        switch data.systemsVisited {
        case 1: return "AIMLESS"
        case 2...4: return "MOSTLY AIMLESS"
        case 5...9: return "SCOUT"
        case 10...19: return "SURVEYOR"
        case 20...34: return "PATHFINDER"
        case 35...59: return "RANGER"
        default: return "ELITE EXPLORER"
        }
    }

    var tradeRankTitle: String {
        switch data.tradeProfitCR {
        case ..<15_000: return "PENNILESS"
        case 15_000..<75_000: return "PEDDLER"
        case 75_000..<250_000: return "DEALER"
        case 250_000..<850_000: return "MERCHANT"
        case 850_000..<2_500_000: return "BROKER"
        default: return "ELITE TYCOON"
        }
    }

    func postBanner(_ message: String, duration: Float = 3.5) {
        statusBannerMessage = message
        statusBannerTimer = duration
    }

    func postRadioComms(sender: String, message: String) {
        radioSender = sender
        radioMessage = message
        commsTimer = 11.0
        if !isDocked {
            CockpitAudioManager.shared.playRadioSquelch()
        }
    }

    func stepCommsTicker(dt: Float, systemName: String, stationName: String, securityText: String) {
        commsTimer -= dt
        guard commsTimer <= 0.0 else { return }
        commsTimer = 14.0
        commsIndex += 1

        let chatter: [(String, String)] = [
            ("\(stationName.uppercased()) CONTROL", "Heavy Hauler CSV-Demeter cleared for Approach Lane 04. Maintain 95 m/s inside aperture."),
            ("MINING BARGE [BELT ALPHA]", "Cracked a Deep-Veined Opal motherlode in the Asteroid Belt—tractor beams at full load."),
            ("\(systemName.uppercased()) AUTHORITY", "Security rating \(securityText). Report hostile drone telemetry immediately."),
            ("CONVOY ESCORT [NAV BEACON]", "Trade lane to \(stationName) is green. Watch for raiders near the Forsaken Hulk."),
            ("DEEP SALVAGE CREW", "Picking up encrypted black-box transponders near the Unidentified Signal Source."),
            ("TRADER COMM-LINK", "High-Tech systems are paying peak credit for Deep-Veined Opals and Orbital Cryo Suites.")
        ]
        let pick = chatter[commsIndex % chatter.count]
        radioSender = pick.0
        radioMessage = pick.1
        if !isDocked {
            CockpitAudioManager.shared.playRadioSquelch()
        }
    }

    func recordSystemVisited(_ rawID: UInt64) {
        if !data.visitedSystemRawIDs.contains(rawID) {
            data.visitedSystemRawIDs.append(rawID)
            for i in data.activeMissions.indices where data.activeMissions[i].kind == .survey && !data.activeMissions[i].isCompleted {
                data.activeMissions[i].currentKills += 1
            }
        }
        data.systemsVisited = max(1, data.visitedSystemRawIDs.count)
    }

    func recordPirateKill(callsign: String, isBoss: Bool = false) {
        let bounty = isBoss ? 25_000 : 12_500
        data.totalKills += 1
        data.unclaimedBountiesCR += bounty
        for i in data.activeMissions.indices {
            let m = data.activeMissions[i]
            if !m.isCompleted && (m.kind == .bounty || (m.kind == .bossHunt && isBoss)) {
                data.activeMissions[i].currentKills += 1
            }
        }
        postBanner("TARGET DESTROYED (\(callsign)) • +\(bounty.formatted(.number)) CR BOUNTY", duration: 4.2)
        if isBoss {
            postRadioComms(sender: "SYSTEM AUTHORITY", message: "Confirmed kill on Wanted Dread-Leader \(callsign). Bounty voucher logged.")
        }
        saveToDisk()
    }

    func collectCanister(commodityID: String, label: String, isMiningOre: Bool) {
        let yieldTons = isMiningOre ? activeHull.miningYieldBonus : 1
        let spaceLeft = max(0, data.cargoCapacity - cargoUsedTons)
        guard spaceLeft > 0 else {
            CockpitAudioManager.shared.playUICancel()
            postBanner("CARGO HOLD FULL (\(data.cargoCapacity) T) • SELL CARGO AT STARPORT", duration: 3.5)
            return
        }
        let added = min(spaceLeft, yieldTons)
        data.cargoHold[commodityID, default: 0] += added
        // Salvaged/mined cargo has 0 purchase cost basis so full sell value counts as profit
        if data.cargoAverageCostCR[commodityID] == nil {
            data.cargoAverageCostCR[commodityID] = 0
        }

        // Count canisters (1 per scoop), NOT tonnage yield, for mission progress
        let targetKind: SoloContractKind = isMiningOre ? .mining : .salvage
        for i in data.activeMissions.indices {
            if data.activeMissions[i].kind == targetKind && !data.activeMissions[i].isCompleted {
                data.activeMissions[i].currentKills = min(
                    data.activeMissions[i].requiredKills,
                    data.activeMissions[i].currentKills + 1
                )
            }
        }

        CockpitAudioManager.shared.playTractorScoop()
        postBanner("TRACTOR SCOOP: +\(added)T \(label.uppercased()) (\(cargoUsedTons)/\(data.cargoCapacity) T)", duration: 3.5)
        saveToDisk()
    }

    func buyOrActivateShip(_ hull: ShipHullCatalogItem) -> Bool {
        if cargoUsedTons > hull.cargoCapacity {
            postBanner("CARGO OVERFLOW: SELL \(cargoUsedTons - hull.cargoCapacity) T BEFORE BOARDING \(hull.name.uppercased())")
            return false
        }
        var owned = data.ownedHullIDs ?? ["sf1v_kestrel"]
        if owned.contains(hull.id) {
            data.currentHullID = hull.id
            syncHullCapacity()
            postBanner("SHIPYARD: BOARDED \(hull.name.uppercased())")
            saveToDisk()
            return true
        }

        guard data.credits >= hull.priceCR else {
            postBanner("INSUFFICIENT CREDITS FOR \(hull.name.uppercased())")
            return false
        }

        data.credits -= hull.priceCR
        owned.append(hull.id)
        data.ownedHullIDs = owned
        data.currentHullID = hull.id
        syncHullCapacity()
        postBanner("SHIPYARD: PURCHASED & BOARDED \(hull.name.uppercased())!")
        saveToDisk()
        return true
    }

    private func syncHullCapacity() {
        data.cargoCapacity = activeHull.cargoCapacity
        if data.ownedHullIDs == nil { data.ownedHullIDs = ["sf1v_kestrel"] }
        if data.currentHullID == nil { data.currentHullID = "sf1v_kestrel" }
    }

    func redeemBounties() -> Int {
        let amount = data.unclaimedBountiesCR
        guard amount > 0 else { return 0 }
        data.credits += amount
        data.unclaimedBountiesCR = 0
        postBanner("AUTHORITY CONTACT: REDEEMED +\(amount.formatted(.number)) CR IN BOUNTIES")
        saveToDisk()
        return amount
    }

    @discardableResult
    func claimCompletedMission(_ missionID: String) -> Bool {
        guard let idx = data.activeMissions.firstIndex(where: { $0.id == missionID && $0.isCompleted }) else { return false }
        let reward = data.activeMissions[idx].rewardCR
        data.credits += reward
        data.activeMissions.remove(at: idx)
        if data.activeMissions.count < 3 {
            seedStarterMissions()
        }
        postBanner("MISSION COMPLETE • CREDITED +\(reward.formatted(.number)) CR")
        saveToDisk()
        return true
    }

    func marketListings(for economy: Economy, stationSeed: Int) -> [StationMarketListing] {
        Self.allCommodities.enumerated().map { idx, item in
            let jitter = ((stationSeed + idx * 17) % 11) - 5
            let jitterFactor = 1.0 + Double(jitter) * 0.015
            let priceMultiplier: Double
            let supplyTag: String

            if item.producedBy == economy {
                priceMultiplier = 0.74 * jitterFactor
                supplyTag = "HIGH SUPPLY (BUY CHEAP)"
            } else if item.consumedBy == economy {
                priceMultiplier = 1.34 * jitterFactor
                supplyTag = "HIGH DEMAND (SELL HIGH)"
            } else {
                priceMultiplier = 1.00 * jitterFactor
                supplyTag = "BALANCED MARKET"
            }

            let buyPrice = max(100, Int((Double(item.basePriceCR) * priceMultiplier).rounded()))
            let sellPrice = max(90, Int((Double(buyPrice) * 0.96).rounded()))
            return StationMarketListing(
                id: item.id,
                commodity: item,
                buyPriceCR: buyPrice,
                sellPriceCR: sellPrice,
                supplyTag: supplyTag
            )
        }
    }

    @discardableResult
    func buyCommodity(_ listing: StationMarketListing, quantity: Int = 1) -> Bool {
        let freeBay = max(0, data.cargoCapacity - cargoUsedTons)
        guard freeBay > 0 else {
            postBanner("CARGO HOLD FULL (\(data.cargoCapacity) T)")
            return false
        }
        let maxAffordable = data.credits / max(1, listing.buyPriceCR)
        guard maxAffordable > 0 else {
            postBanner("INSUFFICIENT CREDITS")
            return false
        }
        let qty = min(max(1, quantity), min(freeBay, maxAffordable))
        let totalCost = qty * listing.buyPriceCR
        let prevQty = data.cargoHold[listing.id, default: 0]
        let prevAvg = data.cargoAverageCostCR[listing.id, default: listing.buyPriceCR]
        let newQty = prevQty + qty
        data.cargoAverageCostCR[listing.id] = ((prevQty * prevAvg) + totalCost) / max(1, newQty)
        data.credits -= totalCost
        data.cargoHold[listing.id] = newQty
        postBanner("PURCHASED \(qty)T \(listing.commodity.name.uppercased()) (-\(totalCost.formatted(.number)) CR)")
        saveToDisk()
        return true
    }

    @discardableResult
    func sellCommodity(_ listing: StationMarketListing, quantity: Int = 1) -> Bool {
        let held = data.cargoHold[listing.id, default: 0]
        guard held > 0 else { return false }
        let qty = min(max(1, quantity), held)
        let avgCost = data.cargoAverageCostCR[listing.id, default: listing.commodity.basePriceCR]
        let revenue = qty * listing.sellPriceCR
        let realProfit = max(0, (listing.sellPriceCR - avgCost) * qty)
        let remaining = held - qty
        if remaining == 0 {
            data.cargoHold.removeValue(forKey: listing.id)
            data.cargoAverageCostCR.removeValue(forKey: listing.id)
        } else {
            data.cargoHold[listing.id] = remaining
        }
        data.credits += revenue
        data.tradeProfitCR += realProfit
        postBanner("SOLD \(qty)T \(listing.commodity.name.uppercased()) (+\(revenue.formatted(.number)) CR)")
        saveToDisk()
        return true
    }

    @discardableResult
    func upgradeModule(kind: String, costCR: Int? = nil) -> Bool {
        let current = grade(for: kind)
        guard current < 4 else { return false }
        let resolvedCost = costCR ?? outfittingUpgradeCost(kind: kind, currentGrade: current)
        guard data.credits >= resolvedCost else {
            postBanner("INSUFFICIENT CREDITS (\(resolvedCost.formatted(.number)) CR REQ)")
            return false
        }
        switch kind {
        case "FSD": data.fsdGrade += 1
        case "SHIELD": data.shieldGrade += 1
        case "THRUSTER": data.thrusterGrade += 1
        case "WEAPON": data.weaponGrade += 1
        default: return false
        }
        data.credits -= resolvedCost
        postBanner("OUTFITTING INSTALLED: \(kind) CLASS \(gradeLetter(for: kind))")
        saveToDisk()
        return true
    }

    private func gradeLetter(for kind: String) -> String {
        switch grade(for: kind) {
        case 1: return "D"
        case 2: return "C"
        case 3: return "B"
        default: return "A"
        }
    }

    private func seedStarterMissions() {
        let existingIDs = Set(data.activeMissions.map(\.id))
        let pool: [SoloContractMission] = [
            SoloContractMission(
                id: "msn_bounty_1", title: "PATROL SWEEP: ELIMINATE 2 RAIDERS",
                description: "Destroy 2 wanted drones in the combat pocket or station perimeter.",
                rewardCR: 28_000, requiredKills: 2, currentKills: 0, contractKindRaw: SoloContractKind.bounty.rawValue
            ),
            SoloContractMission(
                id: "msn_mining_1", title: "MINING QUOTA: SCOOP 3 ORE CANISTERS",
                description: "Blast mineral asteroids in Belt Alpha and tractor-scoop 3 ore canisters.",
                rewardCR: 34_000, requiredKills: 3, currentKills: 0, contractKindRaw: SoloContractKind.mining.rawValue
            ),
            SoloContractMission(
                id: "msn_salvage_1", title: "SALVAGE OP: RECOVER 2 WRECK CORES",
                description: "Recover 2 salvage canisters from raiders, derelict hulks, or Signal Sources.",
                rewardCR: 30_000, requiredKills: 2, currentKills: 0, contractKindRaw: SoloContractKind.salvage.rawValue
            ),
            SoloContractMission(
                id: "msn_boss_1", title: "HIGH-VALUE TARGET: PIRATE LORD",
                description: "Track down and neutralize 1 Dread-Leader raider signature.",
                rewardCR: 55_000, requiredKills: 1, currentKills: 0, contractKindRaw: SoloContractKind.bossHunt.rawValue
            ),
            SoloContractMission(
                id: "msn_survey_1", title: "SYSTEM SURVEY: CHART 2 NEW SYSTEMS",
                description: "Jump to 2 previously unvisited star systems using the Star Chart.",
                rewardCR: 42_000, requiredKills: 2, currentKills: 0, contractKindRaw: SoloContractKind.survey.rawValue
            )
        ]

        for m in pool where !existingIDs.contains(m.id) && data.activeMissions.count < 3 {
            data.activeMissions.append(m)
        }
    }

    private var saveDirectoryURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    private var saveFileURL: URL? {
        saveDirectoryURL?.appendingPathComponent("starfall_commander_save.json")
    }

    private var backupFileURL: URL? {
        saveDirectoryURL?.appendingPathComponent("starfall_commander_save.backup.json")
    }

    func saveToDisk() {
        guard let url = saveFileURL, let backupURL = backupFileURL else { return }
        let snapshot = data
        Task.detached(priority: .utility) {
            guard let encoded = try? JSONEncoder().encode(snapshot) else { return }
            let fm = FileManager.default
            if fm.fileExists(atPath: url.path) {
                try? fm.removeItem(at: backupURL)
                try? fm.copyItem(at: url, to: backupURL)
            }
            try? encoded.write(to: url, options: .atomic)
        }
    }

    func loadFromDisk() {
        guard let url = saveFileURL else { return }
        if let raw = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(CommanderSaveData.self, from: raw) {
            data = decoded
            return
        }
        if let backupURL = backupFileURL,
           let raw = try? Data(contentsOf: backupURL),
           let decoded = try? JSONDecoder().decode(CommanderSaveData.self, from: raw) {
            data = decoded
            postBanner("PRIMARY SAVE CORRUPT — RESTORED BACKUP SNAPSHOT", duration: 5.0)
        }
    }
}
