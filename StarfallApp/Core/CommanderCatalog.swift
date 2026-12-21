import Foundation
import StarfallGalaxy

struct ShipHullCatalogItem: Identifiable, Sendable {
    let id: String
    let name: String
    let roleTitle: String
    let summary: String
    let priceCR: Int
    let cargoCapacity: Int
    let baseShieldHP: Float
    let baseHullHP: Float
    let tractorRangeMetres: Double
    let miningYieldBonus: Int
    let jumpRangeBonusLY: Double
    let weaponDamageMultiplier: Float
    let flightSpec: ShipSpec

    var artworkAssetName: String {
        switch id {
        case "sf2a_viper": return "art_ship_viper"
        case "sf4c_cobra": return "art_ship_cobra"
        case "sf7t_atlas": return "art_ship_atlas"
        case "sf9x_astrolabe": return "art_ship_astrolabe"
        default: return "art_ship_kestrel"
        }
    }
}

struct CommodityItem: Identifiable, Sendable {
    let id: String
    let name: String
    let category: String
    let basePriceCR: Int
    let producedBy: Economy
    let consumedBy: Economy

    var exportHintText: String {
        "PRODUCED BY \(producedBy.rawValue.uppercased()) → EXPORT TO \(consumedBy.rawValue.uppercased()) (+75%)"
    }
}

struct StationMarketListing: Identifiable, Sendable {
    let id: String
    let commodity: CommodityItem
    let buyPriceCR: Int
    let sellPriceCR: Int
    let supplyTag: String
}

enum SoloContractKind: String, Codable, Sendable {
    case bounty = "BOUNTY SWEEP"
    case bossHunt = "PIRATE LORD HUNT"
    case mining = "MINING QUOTA"
    case salvage = "SALVAGE RECOVERY"
    case survey = "SYSTEM SURVEY"
}

struct SoloContractMission: Identifiable, Codable, Sendable {
    let id: String
    let title: String
    let description: String
    let rewardCR: Int
    let requiredKills: Int
    var currentKills: Int
    var contractKindRaw: String?

    var kind: SoloContractKind {
        SoloContractKind(rawValue: contractKindRaw ?? "") ?? .bounty
    }

    var isCompleted: Bool { currentKills >= requiredKills }
}

/// Versioned save schema (`schemaVersion = 2`) with tolerant decoding for legacy v1 saves.
struct CommanderSaveData: Codable, Sendable {
    var schemaVersion: Int = 2
    var commanderName: String = "CMDR ISIDRO"
    var credits: Int = 25_000
    var unclaimedBountiesCR: Int = 0
    var totalKills: Int = 0
    var systemsVisited: Int = 1
    var visitedSystemRawIDs: [UInt64] = [Galaxy().sol.id.rawValue]
    var tradeProfitCR: Int = 0
    var currentSystemRawID: UInt64 = Galaxy().sol.id.rawValue
    var currentHullID: String? = "sf1v_kestrel"
    var ownedHullIDs: [String]? = ["sf1v_kestrel"]
    var fuelTons: Float = 16.0
    var maxFuelTons: Float = 16.0
    var cargoCapacity: Int = 20
    var cargoHold: [String: Int] = [:]
    var cargoAverageCostCR: [String: Int] = [:]
    var fsdGrade: Int = 1        // 1..4 (Class D..A)
    var shieldGrade: Int = 1     // 1..4
    var thrusterGrade: Int = 1   // 1..4
    var weaponGrade: Int = 1     // 1..4
    var activeMissions: [SoloContractMission] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let solRaw = Galaxy().sol.id.rawValue
        schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        commanderName = try c.decodeIfPresent(String.self, forKey: .commanderName) ?? "CMDR ISIDRO"
        credits = try c.decodeIfPresent(Int.self, forKey: .credits) ?? 25_000
        unclaimedBountiesCR = try c.decodeIfPresent(Int.self, forKey: .unclaimedBountiesCR) ?? 0
        totalKills = try c.decodeIfPresent(Int.self, forKey: .totalKills) ?? 0
        currentSystemRawID = try c.decodeIfPresent(UInt64.self, forKey: .currentSystemRawID) ?? solRaw
        let loadedVisited = try c.decodeIfPresent([UInt64].self, forKey: .visitedSystemRawIDs) ?? [solRaw, currentSystemRawID]
        visitedSystemRawIDs = Array(Set(loadedVisited))
        systemsVisited = max(try c.decodeIfPresent(Int.self, forKey: .systemsVisited) ?? 1, visitedSystemRawIDs.count)
        tradeProfitCR = try c.decodeIfPresent(Int.self, forKey: .tradeProfitCR) ?? 0
        currentHullID = try c.decodeIfPresent(String.self, forKey: .currentHullID) ?? "sf1v_kestrel"
        ownedHullIDs = try c.decodeIfPresent([String].self, forKey: .ownedHullIDs) ?? ["sf1v_kestrel"]
        fuelTons = try c.decodeIfPresent(Float.self, forKey: .fuelTons) ?? 16.0
        maxFuelTons = try c.decodeIfPresent(Float.self, forKey: .maxFuelTons) ?? 16.0
        cargoCapacity = try c.decodeIfPresent(Int.self, forKey: .cargoCapacity) ?? 20
        cargoHold = try c.decodeIfPresent([String: Int].self, forKey: .cargoHold) ?? [:]
        cargoAverageCostCR = try c.decodeIfPresent([String: Int].self, forKey: .cargoAverageCostCR) ?? [:]
        fsdGrade = try c.decodeIfPresent(Int.self, forKey: .fsdGrade) ?? 1
        shieldGrade = try c.decodeIfPresent(Int.self, forKey: .shieldGrade) ?? 1
        thrusterGrade = try c.decodeIfPresent(Int.self, forKey: .thrusterGrade) ?? 1
        weaponGrade = try c.decodeIfPresent(Int.self, forKey: .weaponGrade) ?? 1
        activeMissions = try c.decodeIfPresent([SoloContractMission].self, forKey: .activeMissions) ?? []
        schemaVersion = 2
    }
}

enum CommanderCatalog {
    static let shipyardCatalog: [ShipHullCatalogItem] = [
        ShipHullCatalogItem(
            id: "sf1v_kestrel",
            name: "SF-1V Kestrel",
            roleTitle: "Light Multi-Role Scout",
            summary: "Balanced starter delta starfighter with nimble pitch authority and 20T modular cargo bay.",
            priceCR: 0,
            cargoCapacity: 20,
            baseShieldHP: 100.0,
            baseHullHP: 100.0,
            tractorRangeMetres: 130.0,
            miningYieldBonus: 1,
            jumpRangeBonusLY: 0.0,
            weaponDamageMultiplier: 1.0,
            flightSpec: ShipSpec.loadStarterSpec()
        ),
        ShipHullCatalogItem(
            id: "sf2a_viper",
            name: "SF-2A Viper",
            roleTitle: "Heavy Combat Interceptor",
            summary: "High-velocity bounty-hunting interceptor with twin overcharged hardpoints (+30% DPS) and 305 m/s cruise speed.",
            priceCR: 185_000,
            cargoCapacity: 18,
            baseShieldHP: 140.0,
            baseHullHP: 125.0,
            tractorRangeMetres: 145.0,
            miningYieldBonus: 1,
            jumpRangeBonusLY: 1.5,
            weaponDamageMultiplier: 1.30,
            flightSpec: ShipSpec(
                id: "sf2a_viper", name: "SF-2A Viper", shipClass: "Heavy Interceptor",
                maxSpeed: 305.0, reverseMaxSpeed: 150.0, boostSpeed: 495.0,
                forwardAcceleration: 118.0, reverseAcceleration: 78.0, lateralAcceleration: 84.0, verticalAcceleration: 84.0,
                pitchRateDeg: 74.0, rollRateDeg: 112.0, yawRateDeg: 66.0, angularResponse: 12.5, linearDampingFA: 6.0,
                boostDuration: 2.4, boostCooldown: 3.8, boostAcceleration: 255.0
            )
        ),
        ShipHullCatalogItem(
            id: "sf4c_cobra",
            name: "SF-4C Cobra Mk IV",
            roleTitle: "Medium Multi-Role Combat Trader",
            summary: "Twin-strut frontier cruiser combining 48T cargo capacity, reinforced shields, and +20% weapon output.",
            priceCR: 540_000,
            cargoCapacity: 48,
            baseShieldHP: 180.0,
            baseHullHP: 175.0,
            tractorRangeMetres: 170.0,
            miningYieldBonus: 1,
            jumpRangeBonusLY: 3.5,
            weaponDamageMultiplier: 1.20,
            flightSpec: ShipSpec(
                id: "sf4c_cobra", name: "SF-4C Cobra Mk IV", shipClass: "Multi-Role Cruiser",
                maxSpeed: 278.0, reverseMaxSpeed: 135.0, boostSpeed: 460.0,
                forwardAcceleration: 98.0, reverseAcceleration: 68.0, lateralAcceleration: 70.0, verticalAcceleration: 70.0,
                pitchRateDeg: 64.0, rollRateDeg: 96.0, yawRateDeg: 60.0, angularResponse: 11.2, linearDampingFA: 5.6,
                boostDuration: 2.3, boostCooldown: 4.2, boostAcceleration: 230.0
            )
        ),
        ShipHullCatalogItem(
            id: "sf7t_atlas",
            name: "SF-7T Atlas Barge",
            roleTitle: "Industrial Miner & Heavy Freighter",
            summary: "Deep-belt mining & trade vessel with 100T cargo hold, 260m magnetic tractor array, and 2x ore yield.",
            priceCR: 1_350_000,
            cargoCapacity: 100,
            baseShieldHP: 220.0,
            baseHullHP: 250.0,
            tractorRangeMetres: 260.0,
            miningYieldBonus: 2,
            jumpRangeBonusLY: 4.0,
            weaponDamageMultiplier: 1.15,
            flightSpec: ShipSpec(
                id: "sf7t_atlas", name: "SF-7T Atlas Barge", shipClass: "Industrial Miner & Hauler",
                maxSpeed: 235.0, reverseMaxSpeed: 115.0, boostSpeed: 395.0,
                forwardAcceleration: 82.0, reverseAcceleration: 58.0, lateralAcceleration: 62.0, verticalAcceleration: 62.0,
                pitchRateDeg: 54.0, rollRateDeg: 80.0, yawRateDeg: 52.0, angularResponse: 9.8, linearDampingFA: 5.2,
                boostDuration: 2.2, boostCooldown: 4.6, boostAcceleration: 195.0
            )
        ),
        ShipHullCatalogItem(
            id: "sf9x_astrolabe",
            name: "SF-9X Astrolabe Corvette",
            roleTitle: "Endgame Deep-Space Flagship",
            summary: "Pinnacle command corvette with 320 Shield / 300 Hull, +50% weapon damage, +8 LY jump range, and 85T hold.",
            priceCR: 4_200_000,
            cargoCapacity: 85,
            baseShieldHP: 320.0,
            baseHullHP: 300.0,
            tractorRangeMetres: 240.0,
            miningYieldBonus: 2,
            jumpRangeBonusLY: 8.0,
            weaponDamageMultiplier: 1.50,
            flightSpec: ShipSpec(
                id: "sf9x_astrolabe", name: "SF-9X Astrolabe", shipClass: "Command Corvette",
                maxSpeed: 295.0, reverseMaxSpeed: 145.0, boostSpeed: 485.0,
                forwardAcceleration: 112.0, reverseAcceleration: 76.0, lateralAcceleration: 78.0, verticalAcceleration: 78.0,
                pitchRateDeg: 68.0, rollRateDeg: 102.0, yawRateDeg: 64.0, angularResponse: 11.8, linearDampingFA: 5.8,
                boostDuration: 2.6, boostCooldown: 3.6, boostAcceleration: 250.0
            )
        )
    ]

    static let allCommodities: [CommodityItem] = [
        CommodityItem(id: "titanium", name: "Titanium", category: "Metals", basePriceCR: 1_120, producedBy: .refinery, consumedBy: .highTech),
        CommodityItem(id: "superconductors", name: "Superconductors", category: "Materials", basePriceCR: 6_450, producedBy: .refinery, consumedBy: .highTech),
        CommodityItem(id: "quantum_processors", name: "Quantum Processors", category: "Technology", basePriceCR: 8_900, producedBy: .highTech, consumedBy: .industrial),
        CommodityItem(id: "medical_diagnostics", name: "Medical Diagnostic Gear", category: "Technology", basePriceCR: 4_200, producedBy: .highTech, consumedBy: .colony),
        CommodityItem(id: "robotics", name: "Autonomous Robotics", category: "Machinery", basePriceCR: 3_150, producedBy: .industrial, consumedBy: .extraction),
        CommodityItem(id: "power_generators", name: "Fusion Generators", category: "Machinery", basePriceCR: 2_600, producedBy: .industrial, consumedBy: .agriculture),
        CommodityItem(id: "agri_medicines", name: "Agri-Biotech Supplies", category: "Foods & Bio", basePriceCR: 1_850, producedBy: .agriculture, consumedBy: .extraction),
        CommodityItem(id: "luxury_cryo_suites", name: "Orbital Cryo Suites", category: "Passenger Tech", basePriceCR: 5_400, producedBy: .tourism, consumedBy: .highTech),
        CommodityItem(id: "tactical_avionics", name: "Tactical Avionics", category: "Defense", basePriceCR: 7_200, producedBy: .highTech, consumedBy: .military),
        CommodityItem(id: "painite_ore", name: "Core Crystal Ore", category: "Minerals (Mined)", basePriceCR: 7_400, producedBy: .extraction, consumedBy: .refinery),
        CommodityItem(id: "void_opals", name: "Deep-Veined Opals", category: "Deep Minerals (Mined)", basePriceCR: 11_200, producedBy: .extraction, consumedBy: .highTech),
        CommodityItem(id: "salvage_core", name: "Ancient Salvage Core", category: "Recovered Salvage", basePriceCR: 9_600, producedBy: .colony, consumedBy: .highTech)
    ]
}
