import Foundation
import RealityKit
import UIKit
import simd
import StarfallGalaxy

enum DroneBehaviorState: String, Sendable {
    case orbitPatrol = "ORBIT PATROL"
    case strafeAttack = "STRAFE RUN"
    case evadeWeave = "EVASIVE WEAVE"
    case destroyed = "DESTROYED"
}

enum OverviewCategory: String, CaseIterable, Identifiable, Sendable {
    case all = "ALL"
    case hostiles = "HOSTILES"
    case miningLoot = "MINING/LOOT"
    case navTraffic = "NAV/TRAFFIC"

    var id: String { rawValue }
}

struct OverviewContactItem: Identifiable, Sendable {
    let id: String
    let name: String
    let typeBadge: String
    let category: OverviewCategory
    let distanceMetres: Double
    let distanceText: String
    let worldPosition: SIMD3<Double>
    let isHostile: Bool
    let isCanister: Bool
    let isAsteroid: Bool
    let isStation: Bool
    let droneIndex: Int?
    let waypointID: String?
}

struct PowerDistributorState: Sendable {
    var sysPips: Int = 2
    var engPips: Int = 2
    var wepPips: Int = 2

    mutating func allocateSYS() {
        guard sysPips < 4 else { return }
        if wepPips >= engPips && wepPips > 0 {
            wepPips -= 1
            sysPips += 1
        } else if engPips > 0 {
            engPips -= 1
            sysPips += 1
        }
    }

    mutating func allocateENG() {
        guard engPips < 4 else { return }
        if sysPips >= wepPips && sysPips > 0 {
            sysPips -= 1
            engPips += 1
        } else if wepPips > 0 {
            wepPips -= 1
            engPips += 1
        }
    }

    mutating func allocateWEP() {
        guard wepPips < 4 else { return }
        if sysPips >= engPips && sysPips > 0 {
            sysPips -= 1
            wepPips += 1
        } else if engPips > 0 {
            engPips -= 1
            wepPips += 1
        }
    }

    mutating func reset() {
        sysPips = 2
        engPips = 2
        wepPips = 2
    }

    var shieldRegenMultiplier: Float {
        0.45 + Float(sysPips) * 0.30
    }

    var shieldDamageMitigation: Float {
        max(0.42, 1.0 - Float(sysPips) * 0.13)
    }

    var engineSpeedMultiplier: Float {
        0.84 + Float(engPips) * 0.08
    }

    var boostRechargeMultiplier: Float {
        0.55 + Float(engPips) * 0.25
    }

    var weaponRechargeMultiplier: Float {
        0.45 + Float(wepPips) * 0.32
    }
}

@MainActor
final class CombatDroneInstance {
    let id: String
    let callsign: String
    let isBoss: Bool
    let rootEntity: Entity
    let shieldBubbleEntity: ModelEntity
    let explosionEntity: ModelEntity
    let patrolCenter: SIMD3<Double>
    let orbitPhaseOffset: Float

    var worldPosition: SIMD3<Double>
    var velocity: SIMD3<Float> = .zero
    var orientation: simd_quatf = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
    var shields: Float = 100.0
    var hull: Float = 100.0
    var state: DroneBehaviorState = .orbitPatrol
    var shieldHitFlashTimer: Float = 0.0
    var respawnTimer: Float = 0.0
    var aiClock: Float = 0.0
    var attackCooldown: Float = 2.0
    var evadeTimer: Float = 0.0
    var strafeTimer: Float = 0.0
    var thrusterHP: Float = 100.0
    var shieldEmitterHP: Float = 100.0
    var weaponEmitterHP: Float = 100.0
    var notifiedDisabledFlags: Int = 0

    static let subsystems = [
        "CHASSIS / HULL",
        "SHIELD EMITTER",
        "VECTOR THRUSTERS",
        "PULSE EMITTER"
    ]

    init(
        id: String,
        callsign: String,
        isBoss: Bool,
        patrolCenter: SIMD3<Double>,
        orbitPhaseOffset: Float,
        rootEntity: Entity,
        shieldBubbleEntity: ModelEntity,
        explosionEntity: ModelEntity
    ) {
        self.id = id
        self.callsign = callsign
        self.isBoss = isBoss
        self.patrolCenter = patrolCenter
        self.orbitPhaseOffset = orbitPhaseOffset
        self.worldPosition = patrolCenter + SIMD3<Double>(Double(cos(orbitPhaseOffset)) * 130.0, 0.0, Double(sin(orbitPhaseOffset)) * 130.0)
        self.rootEntity = rootEntity
        self.shieldBubbleEntity = shieldBubbleEntity
        self.explosionEntity = explosionEntity
    }

    var isAlive: Bool {
        state != .destroyed && hull > 0.0
    }
}

@MainActor
final class MineableAsteroidInstance {
    let id: String
    let name: String
    let commodityID: String
    let commodityLabel: String
    let rootEntity: Entity
    let spinAxis: SIMD3<Float>
    let spinSpeed: Float

    var worldPosition: SIMD3<Double>
    var integrity: Float = 100.0
    var droppedHalfCanister: Bool = false
    var respawnTimer: Float = 0.0
    var spinAngle: Float = 0.0

    init(
        id: String,
        name: String,
        commodityID: String,
        commodityLabel: String,
        worldPosition: SIMD3<Double>,
        rootEntity: Entity,
        spinAxis: SIMD3<Float>,
        spinSpeed: Float
    ) {
        self.id = id
        self.name = name
        self.commodityID = commodityID
        self.commodityLabel = commodityLabel
        self.worldPosition = worldPosition
        self.rootEntity = rootEntity
        self.spinAxis = spinAxis
        self.spinSpeed = spinSpeed
    }

    var isIntact: Bool {
        respawnTimer <= 0.0 && integrity > 0.0
    }
}

@MainActor
final class LootCanisterInstance {
    let id: String
    let rootEntity: Entity
    var commodityID: String = "painite_ore"
    var label: String = "Core Crystal Ore"
    var isMiningOre: Bool = true
    var worldPosition: SIMD3<Double> = .zero
    var isActive: Bool = false
    var bobPhase: Float = 0.0

    init(id: String, rootEntity: Entity) {
        self.id = id
        self.rootEntity = rootEntity
    }
}

@MainActor
final class FriendlyTrafficInstance {
    let id: String
    let callsign: String
    let roleBadge: String
    let rootEntity: Entity
    let pointA: SIMD3<Double>
    let pointB: SIMD3<Double>
    let speed: Float
    var worldPosition: SIMD3<Double>
    var headingToB: Bool = true

    init(
        id: String,
        callsign: String,
        roleBadge: String,
        rootEntity: Entity,
        pointA: SIMD3<Double>,
        pointB: SIMD3<Double>,
        speed: Float
    ) {
        self.id = id
        self.callsign = callsign
        self.roleBadge = roleBadge
        self.rootEntity = rootEntity
        self.pointA = pointA
        self.pointB = pointB
        self.speed = speed
        self.worldPosition = pointA
    }
}

@MainActor
final class CombatSystemManager {
    var drones: [CombatDroneInstance] = []
    var asteroids: [MineableAsteroidInstance] = []
    var canisters: [LootCanisterInstance] = []
    var friendlyShips: [FriendlyTrafficInstance] = []

    var lockedDroneIndex: Int? = 0
    var lockedAsteroidIndex: Int? = nil
    var selectedSubsystemIndex: Int = 0
    var distributor = PowerDistributorState()

    // Player combat stats (linear HP scaling; zero quadratic regen/mitigation compounding)
    var playerMaxShieldHP: Float = 100.0
    var playerMaxHullHP: Float = 100.0
    var playerShields: Float = 100.0
    var playerHull: Float = 100.0
    var shieldRegenDelayRemaining: Float = 0.0
    var wasShieldOnline: Bool = true
    var playerShieldHitTimer: Float = 0.0
    var weaponCapacitor: Float = 100.0
    var weaponHeat: Float = 0.0
    var isWeaponOverheated: Bool = false
    var cannonAmmo: Int = 60
    var cannonMaxAmmo: Int = 60
    var cannonReloadTimer: Float = 0.0
    var lastHitWasShield: Bool = true
    var laserVisualTimer: Float = 0.0
    var cannonVisualTimer: Float = 0.0
    var cannonCooldown: Float = 0.0
    var hitMarkerTimer: Float = 0.0
    var totalKills: Int = 0

    // Living-world security & POI scan state
    var authorityActive: Bool = true
    var authorityFireCooldown: Float = 1.6
    var navBeaconScanProgress: Float = 0.0
    var derelictScanProgress: Float = 0.0
    var scannedNavBeacon: Bool = false
    var scannedDerelict: Bool = false
    private weak var sceneRootRef: Entity?

    // Callbacks into CommanderProfile / SceneController
    var onDroneKilled: ((String, Bool) -> Void)?
    var onCanScoopCanister: (() -> Bool)?
    var onCanisterScooped: ((String, String, Bool) -> Void)?
    var onPlayerDestroyedRescue: (() -> Void)?
    var onPOIScanned: ((String, Int) -> Void)?
    var onSubsystemDisabled: ((String, String) -> Void)?

    func syncPlayerCapacities(hull: ShipHullCatalogItem, shieldGrade: Int) {
        let newMaxShield = hull.baseShieldHP * (1.0 + Float(max(1, shieldGrade) - 1) * 0.25)
        let newMaxHull = hull.baseHullHP
        let shieldFrac = playerMaxShieldHP > 0 ? min(1.0, max(0.0, playerShields / playerMaxShieldHP)) : 1.0
        let hullFrac = playerMaxHullHP > 0 ? min(1.0, max(0.0, playerHull / playerMaxHullHP)) : 1.0
        playerMaxShieldHP = newMaxShield
        playerMaxHullHP = newMaxHull
        playerShields = max(0.0, min(newMaxShield, newMaxShield * shieldFrac))
        playerHull = max(1.0, min(newMaxHull, newMaxHull * hullFrac))
    }

    func restorePlayerFull() {
        playerShields = playerMaxShieldHP
        playerHull = playerMaxHullHP
        shieldRegenDelayRemaining = 0.0
        wasShieldOnline = true
        weaponHeat = 0.0
        isWeaponOverheated = false
        cannonAmmo = cannonMaxAmmo
        cannonReloadTimer = 0.0
    }

    // Visual tracer entities attached to root
    private var leftLaserBeam: ModelEntity?
    private var rightLaserBeam: ModelEntity?
    private var cannonTracerBolt: ModelEntity?
    private var enemyLaserBolt: ModelEntity?
    private var enemyLaserTimer: Float = 0.0

    // Haptics
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notifyHaptic = UINotificationFeedbackGenerator()

    func setupCombatEntities(into root: Entity) {
        guard drones.isEmpty else { return }
        sceneRootRef = root

        let patrolCenter = SIMD3<Double>(-220.0, 45.0, -480.0)
        let ussCenter = SIMD3<Double>(-420.0, 130.0, -380.0)
        let specs: [(String, String, Bool, SIMD3<Double>, Float)] = [
            ("drone_1", "SF-D1 WASP", false, patrolCenter, 0.0),
            ("drone_2", "SF-D2 HORNET", false, patrolCenter, 2.09),
            ("drone_3", "SF-D3 MANTIS", false, patrolCenter, 4.18),
            ("drone_boss", "ACE VORTEX-1 [DREAD]", true, ussCenter, 1.05)
        ]

        for (id, name, isBoss, center, phase) in specs {
            let (entity, shieldSphere, explosionSphere) = CombatEntityBuilder.makeDroneEntity(name: name, isBoss: isBoss)
            root.addChild(entity)
            let instance = CombatDroneInstance(
                id: id,
                callsign: name,
                isBoss: isBoss,
                patrolCenter: center,
                orbitPhaseOffset: phase,
                rootEntity: entity,
                shieldBubbleEntity: shieldSphere,
                explosionEntity: explosionSphere
            )
            entity.components.set(WorldPositionComponent(instance.worldPosition))
            drones.append(instance)
        }

        // 2. Build Procedural 3D Mineable Asteroid Belt at (-380, -35, -640) & USS Crystalline pocket
        setupAsteroidBelt(into: root)

        // 3. Build 3D Loot & Ore Canister Pool (with starter salvage near Derelict Hulk & USS)
        setupLootCanisterPool(into: root)

        // 4. Build Living Friendly Traffic (Authority Enforcer, Heavy Trade Freighter, Belt Mining Barge)
        setupFriendlyTraffic(into: root)

        // 5. Build Forsaken Relay Hulk & Salvage Beacon at (480, -75, -560)
        let derelict = CombatEntityBuilder.makeDerelictRelayHulkEntity(worldPosition: SIMD3<Double>(480.0, -75.0, -560.0))
        root.addChild(derelict)

        // 6. Build Orbital Nav Beacon at (140, 110, -320)
        let beacon = CombatEntityBuilder.makeNavBeaconEntity(worldPosition: SIMD3<Double>(140.0, 110.0, -320.0))
        root.addChild(beacon)

        // 7. Build Weapon Beam & Tracer visuals
        let beamMesh = MeshResource.generateBox(size: SIMD3<Float>(0.22, 0.22, 240.0), cornerRadius: 0.08)
        let beamMat = UnlitMaterial(color: UIColor(red: 0.15, green: 0.95, blue: 1.0, alpha: 1.0))
        let lBeam = ModelEntity(mesh: beamMesh, materials: [beamMat])
        let rBeam = ModelEntity(mesh: beamMesh, materials: [beamMat])
        lBeam.isEnabled = false
        rBeam.isEnabled = false
        root.addChild(lBeam)
        root.addChild(rBeam)
        leftLaserBeam = lBeam
        rightLaserBeam = rBeam

        let boltMesh = MeshResource.generateSphere(radius: 0.65)
        let boltMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.72, blue: 0.20, alpha: 1.0))
        let bolt = ModelEntity(mesh: boltMesh, materials: [boltMat])
        bolt.isEnabled = false
        root.addChild(bolt)
        cannonTracerBolt = bolt

        let enemyBeamMesh = MeshResource.generateBox(size: SIMD3<Float>(0.32, 0.32, 180.0), cornerRadius: 0.10)
        let enemyBeamMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.18, blue: 0.20, alpha: 1.0))
        let eBolt = ModelEntity(mesh: enemyBeamMesh, materials: [enemyBeamMat])
        eBolt.isEnabled = false
        root.addChild(eBolt)
        enemyLaserBolt = eBolt
    }

    private func setupAsteroidBelt(into root: Entity) {
        let beltCenter = SIMD3<Double>(-380.0, -35.0, -640.0)
        let configs: [(String, String, String, SIMD3<Double>, Float, UIColor)] = [
            ("AST-01 TITANIUM", "titanium", "Titanium Ore", SIMD3<Double>(0, 0, 0), 9.5, UIColor(red: 0.52, green: 0.48, blue: 0.42, alpha: 1.0)),
            ("AST-02 CORE CRYSTAL", "painite_ore", "Core Crystal Ore", SIMD3<Double>(-65, 22, -45), 11.0, UIColor(red: 0.85, green: 0.32, blue: 0.24, alpha: 1.0)),
            ("AST-03 VOID OPAL", "void_opals", "Void Opal Crystals", SIMD3<Double>(58, -18, -52), 10.2, UIColor(red: 0.20, green: 0.88, blue: 0.96, alpha: 1.0)),
            ("AST-04 TITANIUM", "titanium", "Titanium Ore", SIMD3<Double>(-42, -28, 60), 8.8, UIColor(red: 0.48, green: 0.45, blue: 0.40, alpha: 1.0)),
            ("AST-05 CORE CRYSTAL", "painite_ore", "Core Crystal Ore", SIMD3<Double>(74, 30, 38), 12.0, UIColor(red: 0.88, green: 0.36, blue: 0.22, alpha: 1.0)),
            ("AST-06 VOID OPAL", "void_opals", "Void Opal Crystals", SIMD3<Double>(12, 42, -88), 9.6, UIColor(red: 0.22, green: 0.92, blue: 1.00, alpha: 1.0)),
            ("AST-07 TITANIUM", "titanium", "Titanium Ore", SIMD3<Double>(-88, 12, 18), 10.5, UIColor(red: 0.54, green: 0.50, blue: 0.44, alpha: 1.0)),
            ("AST-08 MOTHERLODE", "void_opals", "Void Opal Crystals", SIMD3<Double>(-40, 165, 240), 13.5, UIColor(red: 0.25, green: 0.95, blue: 1.00, alpha: 1.0))
        ]

        for (idx, cfg) in configs.enumerated() {
            let pos = beltCenter + cfg.3
            let entity = CombatEntityBuilder.makeAsteroidEntity(name: cfg.0, radius: cfg.4, veinColor: cfg.5, commodityID: cfg.1)
            entity.components.set(WorldPositionComponent(pos))
            root.addChild(entity)

            let axis = simd_normalize(SIMD3<Float>(Float(idx % 3) + 0.3, 1.0, Float(idx % 2) - 0.5))
            let ast = MineableAsteroidInstance(
                id: "asteroid_\(idx)",
                name: cfg.0,
                commodityID: cfg.1,
                commodityLabel: cfg.2,
                worldPosition: pos,
                rootEntity: entity,
                spinAxis: axis,
                spinSpeed: 0.25 + Float(idx % 4) * 0.08
            )
            asteroids.append(ast)
        }
    }

    /// Resets and scales local drones, Authority escort, asteroids, salvage & POI scans on system arrival.
    func resetForSystem(_ system: StarSystem) {
        let security = system.settlement?.security
        let isHighSec = (security == .high)
        let isLowOrLawless = (security == .low || security == nil)
        let activeRaiderCount: Int = isHighSec ? 2 : (isLowOrLawless ? 3 : 3)
        authorityActive = (system.settlement != nil && !isLowOrLawless)
        if let auth = friendlyShips.first(where: { $0.id == "friendly_auth_1" }) {
            auth.rootEntity.isEnabled = authorityActive
        }

        for (idx, drone) in drones.enumerated() {
            drone.thrusterHP = 100.0
            drone.shieldEmitterHP = 100.0
            drone.weaponEmitterHP = 100.0
            drone.notifiedDisabledFlags = 0
            drone.evadeTimer = 0.0
            drone.strafeTimer = 0.0
            drone.shields = 100.0
            drone.hull = 100.0
            drone.attackCooldown = 1.6
            if !drone.isBoss && idx >= activeRaiderCount {
                drone.state = .destroyed
                drone.respawnTimer = 999_999.0
                drone.rootEntity.isEnabled = false
            } else {
                drone.state = .orbitPatrol
                drone.respawnTimer = 0.0
                drone.rootEntity.isEnabled = true
            }
        }
        lockedDroneIndex = drones.firstIndex(where: { $0.isAlive })
        lockedAsteroidIndex = nil

        for ast in asteroids {
            ast.integrity = 100.0
            ast.droppedHalfCanister = false
            ast.respawnTimer = 0.0
            ast.rootEntity.isEnabled = true
        }
        for can in canisters {
            can.isActive = false
            can.rootEntity.isEnabled = false
        }
        scannedNavBeacon = false
        scannedDerelict = false
        navBeaconScanProgress = 0.0
        derelictScanProgress = 0.0

        spawnCanister(at: SIMD3<Double>(465.0, -68.0, -540.0), commodityID: "salvage_core", label: "Ancient Salvage Core", isMiningOre: false)
        spawnCanister(at: SIMD3<Double>(-405.0, 122.0, -365.0), commodityID: "salvage_core", label: "Ancient Salvage Core", isMiningOre: false)
    }

    private func setupLootCanisterPool(into root: Entity) {
        for i in 0..<18 {
            let entity = CombatEntityBuilder.makeCanisterEntity(name: "LootCanister_\(i)")
            entity.isEnabled = false
            root.addChild(entity)
            let can = LootCanisterInstance(id: "canister_\(i)", rootEntity: entity)
            canisters.append(can)
        }

        // Seed 2 starter Ancient Salvage Core canisters near Forsaken Relay Hulk & USS
        spawnCanister(
            at: SIMD3<Double>(465.0, -68.0, -540.0),
            commodityID: "salvage_core",
            label: "Ancient Salvage Core",
            isMiningOre: false
        )
        spawnCanister(
            at: SIMD3<Double>(-405.0, 122.0, -365.0),
            commodityID: "salvage_core",
            label: "Ancient Salvage Core",
            isMiningOre: false
        )
    }

    private func setupFriendlyTraffic(into root: Entity) {
        let authEntity = CombatEntityBuilder.makeFriendlyShipEntity(
            name: "AUTH-ENFORCER 01",
            accentColor: UIColor(red: 0.18, green: 0.95, blue: 0.55, alpha: 1.0),
            scale: 2.3
        )
        root.addChild(authEntity)
        friendlyShips.append(
            FriendlyTrafficInstance(
                id: "friendly_auth_1",
                callsign: "AUTH-ENFORCER 01",
                roleBadge: "AUTHORITY POLICE",
                rootEntity: authEntity,
                pointA: SIMD3<Double>(-60.0, 25.0, -680.0),
                pointB: SIMD3<Double>(-200.0, 45.0, -480.0),
                speed: 46.0
            )
        )

        let haulerEntity = CombatEntityBuilder.makeFriendlyShipEntity(
            name: "CSV-DEMETER HAULER",
            accentColor: UIColor(red: 0.25, green: 0.85, blue: 1.00, alpha: 1.0),
            scale: 3.4
        )
        root.addChild(haulerEntity)
        friendlyShips.append(
            FriendlyTrafficInstance(
                id: "friendly_hauler_1",
                callsign: "CSV-DEMETER HAULER",
                roleBadge: "TRADE CONVOY",
                rootEntity: haulerEntity,
                pointA: SIMD3<Double>(140.0, 110.0, -320.0),
                pointB: SIMD3<Double>(0.0, 12.0, -760.0),
                speed: 32.0
            )
        )

        let minerEntity = CombatEntityBuilder.makeFriendlyShipEntity(
            name: "BARGE OPAL-7",
            accentColor: UIColor(red: 1.00, green: 0.78, blue: 0.22, alpha: 1.0),
            scale: 2.8
        )
        root.addChild(minerEntity)
        friendlyShips.append(
            FriendlyTrafficInstance(
                id: "friendly_miner_1",
                callsign: "BARGE OPAL-7",
                roleBadge: "MINING VESSEL",
                rootEntity: minerEntity,
                pointA: SIMD3<Double>(-340.0, -20.0, -600.0),
                pointB: SIMD3<Double>(-420.0, -40.0, -680.0),
                speed: 24.0
            )
        )
    }

    func spawnCanister(at position: SIMD3<Double>, commodityID: String, label: String, isMiningOre: Bool) {
        guard let can = canisters.first(where: { !$0.isActive }) else { return }
        can.commodityID = commodityID
        can.label = label
        can.isMiningOre = isMiningOre
        can.worldPosition = position
        can.isActive = true
        can.rootEntity.isEnabled = true
        can.rootEntity.components.set(WorldPositionComponent(position))
    }

    /// Manually tractor-scoops the nearest active canister within extended range (only removes if hold accepts it).
    func tractorNearestCanister(playerWorldPos: SIMD3<Double>, maxRange: Double) -> Bool {
        var bestCan: LootCanisterInstance?
        var bestDist = maxRange
        for can in canisters where can.isActive {
            let d = simd_length(can.worldPosition - playerWorldPos)
            if d <= bestDist {
                bestDist = d
                bestCan = can
            }
        }
        guard let target = bestCan else { return false }
        guard onCanScoopCanister?() ?? true else {
            onCanisterScooped?(target.commodityID, target.label, target.isMiningOre)
            return false
        }
        target.isActive = false
        target.rootEntity.isEnabled = false
        onCanisterScooped?(target.commodityID, target.label, target.isMiningOre)
        return true
    }

    /// Returns the unit vector toward the locked target (drone or asteroid) in ship-local space (where forward is -Z).
    func lockedTargetShipLocalDirection(playerWorldPos: SIMD3<Double>, playerOrientation: simd_quatf) -> SIMD3<Float>? {
        if let aIdx = lockedAsteroidIndex, aIdx < asteroids.count, asteroids[aIdx].isIntact {
            let delta = asteroids[aIdx].worldPosition - playerWorldPos
            let len = simd_length(delta)
            guard len > 1.0 else { return nil }
            let unitWorld = SIMD3<Float>(Float(delta.x / len), Float(delta.y / len), Float(delta.z / len))
            return playerOrientation.inverse.act(unitWorld)
        }
        guard let idx = lockedDroneIndex, idx < drones.count, drones[idx].isAlive else { return nil }
        let delta = drones[idx].worldPosition - playerWorldPos
        let len = simd_length(delta)
        guard len > 1.0 else { return nil }
        let unitWorld = SIMD3<Float>(Float(delta.x / len), Float(delta.y / len), Float(delta.z / len))
        return playerOrientation.inverse.act(unitWorld)
    }

    func stepCombat(
        dt: Float,
        input: InputStateComponent,
        playerWorldPos: SIMD3<Double>,
        playerVelocity: SIMD3<Float>,
        playerOrientation: simd_quatf,
        originFrame: FloatingOriginFrame,
        weaponDamageMultiplier: Float = 1.0,
        shieldBonusMultiplier: Float = 1.0,
        tractorRangeMetres: Double = 140.0
    ) {
        // 1. Handle Power Distributor D-pad triggers + audio ticks
        if input.pipSYS { distributor.allocateSYS(); CockpitAudioManager.shared.playPipTick(step: distributor.sysPips - 1) }
        if input.pipENG { distributor.allocateENG(); CockpitAudioManager.shared.playPipTick(step: distributor.engPips - 1) }
        if input.pipWEP { distributor.allocateWEP(); CockpitAudioManager.shared.playPipTick(step: distributor.wepPips - 1) }
        if input.pipReset { distributor.reset(); CockpitAudioManager.shared.playPipTick(step: 1) }

        // 2. Handle Target Lock [X] & Subsystem Cycle [LB + X]
        if input.targetAheadTriggered {
            selectTargetNearestBoresight(playerWorldPos: playerWorldPos, playerOrientation: playerOrientation)
            CockpitAudioManager.shared.playTargetLock()
            lightImpact.impactOccurred()
        }
        if input.nextSubsystemTriggered {
            selectedSubsystemIndex = (selectedSubsystemIndex + 1) % CombatDroneInstance.subsystems.count
            lightImpact.impactOccurred()
        }

        if let idx = lockedDroneIndex, idx < drones.count, !drones[idx].isAlive {
            if let nextAlive = drones.firstIndex(where: { $0.isAlive }) {
                lockedDroneIndex = nextAlive
            }
        }

        // 3. Recharge player shields (with post-hit delay), cool weapon heat, reload cannons & recharge WEP cap
        playerShieldHitTimer = max(0.0, playerShieldHitTimer - dt)
        shieldRegenDelayRemaining = max(0.0, shieldRegenDelayRemaining - dt)
        if shieldRegenDelayRemaining <= 0.0 && playerShields < playerMaxShieldHP {
            let regenRate = 5.2 * distributor.shieldRegenMultiplier * (playerMaxShieldHP / 100.0)
            playerShields = min(playerMaxShieldHP, playerShields + regenRate * dt)
            if !wasShieldOnline && playerShields >= playerMaxShieldHP {
                wasShieldOnline = true
                CockpitAudioManager.shared.playShieldOnline()
            }
        }
        weaponCapacitor = min(100.0, weaponCapacitor + 14.5 * distributor.weaponRechargeMultiplier * dt)
        weaponHeat = max(0.0, weaponHeat - 22.0 * dt)
        if isWeaponOverheated && weaponHeat < 70.0 {
            isWeaponOverheated = false
            CockpitAudioManager.shared.playAvionicsToggle(enabled: true)
        }
        if cannonReloadTimer > 0.0 {
            cannonReloadTimer = max(0.0, cannonReloadTimer - dt)
            if cannonReloadTimer <= 0.0 {
                cannonAmmo = cannonMaxAmmo
                CockpitAudioManager.shared.playAvionicsToggle(enabled: true)
            }
        }

        // 3b. Proximity POI Scan (Nav Beacon & Derelict Relay Hulk)
        stepPOIScans(dt: dt, playerWorldPos: playerWorldPos)

        // 4. Step AI drones (including enemy return fire!)
        enemyLaserTimer = max(0.0, enemyLaserTimer - dt)
        if enemyLaserTimer <= 0.0 {
            enemyLaserBolt?.isEnabled = false
        }

        let forwardFloat = playerOrientation.act(SIMD3<Float>(0, 0, -1))
        for drone in drones {
            stepSingleDrone(
                drone: drone,
                dt: dt,
                playerWorldPos: playerWorldPos,
                originFrame: originFrame,
                shieldBonusMultiplier: shieldBonusMultiplier
            )
        }

        // 5. Step Mineable Asteroids
        for ast in asteroids {
            if ast.respawnTimer > 0.0 {
                ast.respawnTimer -= dt
                if ast.respawnTimer <= 0.0 {
                    ast.integrity = 100.0
                    ast.droppedHalfCanister = false
                    ast.rootEntity.isEnabled = true
                }
            } else {
                ast.spinAngle += ast.spinSpeed * dt
                ast.rootEntity.orientation = simd_quatf(angle: ast.spinAngle, axis: ast.spinAxis)
                ast.rootEntity.position = originFrame.localPosition(for: ast.worldPosition)
            }
        }

        // 6. Step Loot & Ore Canisters + Magnetic Tractor Beam Auto-Scoop
        for can in canisters where can.isActive {
            can.bobPhase += dt * 2.2
            let delta = playerWorldPos - can.worldPosition
            let dist = simd_length(delta)

            if dist <= tractorRangeMetres {
                let pullSpeed = max(55.0, Double(tractorRangeMetres) * 0.65)
                let stepDist = min(dist, pullSpeed * Double(dt))
                if dist < 16.0 {
                    if onCanScoopCanister?() ?? true {
                        can.isActive = false
                        can.rootEntity.isEnabled = false
                        onCanisterScooped?(can.commodityID, can.label, can.isMiningOre)
                        continue
                    }
                    // Cargo hold full — leave canister floating intact in space
                } else {
                    let dir = delta / max(1.0, dist)
                    can.worldPosition += dir * stepDist
                }
            }

            can.rootEntity.components.set(WorldPositionComponent(can.worldPosition))
            var localPos = originFrame.localPosition(for: can.worldPosition)
            localPos.y += sin(can.bobPhase) * 0.45
            can.rootEntity.position = localPos
            can.rootEntity.orientation = simd_quatf(angle: can.bobPhase * 0.8, axis: SIMD3<Float>(0, 1, 0))
        }

        // 7. Step Friendly Traffic (Authority Enforcer engages nearby pirates in Med/High Sec!)
        authorityFireCooldown = max(0.0, authorityFireCooldown - dt)
        for ship in friendlyShips where ship.rootEntity.isEnabled {
            let dest = ship.headingToB ? ship.pointB : ship.pointA
            let delta = dest - ship.worldPosition
            let dist = simd_length(delta)
            if dist < 24.0 {
                ship.headingToB.toggle()
            } else {
                let dir = delta / dist
                ship.worldPosition += dir * Double(ship.speed * dt)
                let fwd = SIMD3<Float>(Float(dir.x), Float(dir.y), Float(dir.z))
                ship.rootEntity.orientation = simd_quatf(from: SIMD3<Float>(0, 0, -1), to: fwd)
            }
            ship.rootEntity.components.set(WorldPositionComponent(ship.worldPosition))
            ship.rootEntity.position = originFrame.localPosition(for: ship.worldPosition)

            if ship.id == "friendly_auth_1" && authorityActive && authorityFireCooldown <= 0.0 {
                if let targetIdx = drones.firstIndex(where: { $0.isAlive && simd_length($0.worldPosition - ship.worldPosition) < 480.0 }) {
                    authorityFireCooldown = 1.6
                    applyDamage(to: drones[targetIdx], index: targetIdx, shieldDmg: 10.0, hullDmg: 8.0, playerWorldPos: playerWorldPos, preserveLock: true)
                }
            }
        }

        // 8. Handle Player Weapons (Fixed-ish 10° Pulse Lasers + 18° Gimbal Multi-Cannons with heat & ammo)
        cannonCooldown = max(0.0, cannonCooldown - dt)
        hitMarkerTimer = max(0.0, hitMarkerTimer - dt)

        let playerLocal = originFrame.localPosition(for: playerWorldPos)
        let laserHit = findBestTarget(forward: forwardFloat, playerWorldPos: playerWorldPos, minDot: 0.984, droneRange: 1_150.0, astRange: 850.0)
        let cannonHit = findBestTarget(forward: forwardFloat, playerWorldPos: playerWorldPos, minDot: 0.951, droneRange: 1_050.0, astRange: 760.0)

        // Primary Fire (RT): Tight-cone Pulse Lasers (shield strip & thermal mining)
        if input.primaryFireHeld {
            if !isWeaponOverheated && weaponCapacitor >= 2.5 {
                weaponCapacitor = max(0.0, weaponCapacitor - 22.0 * dt)
                weaponHeat = min(100.0, weaponHeat + 28.0 * dt)
                if weaponHeat >= 100.0 { isWeaponOverheated = true }
                laserVisualTimer = 0.06
                CockpitAudioManager.shared.playLaserPulse()
                ControllerHapticsManager.shared.playLaserPulse()

                let aimDir = laserHit.dir
                let beamOrient = simd_quatf(from: SIMD3<Float>(0, 0, -1), to: aimDir)
                let leftWingOrigin = playerLocal + playerOrientation.act(SIMD3<Float>(-2.1, -0.2, -2.0))
                let rightWingOrigin = playerLocal + playerOrientation.act(SIMD3<Float>(2.1, -0.2, -2.0))
                leftLaserBeam?.position = leftWingOrigin + aimDir * 120.0
                leftLaserBeam?.orientation = beamOrient
                leftLaserBeam?.isEnabled = true
                rightLaserBeam?.position = rightWingOrigin + aimDir * 120.0
                rightLaserBeam?.orientation = beamOrient
                rightLaserBeam?.isEnabled = true

                if let hitIdx = laserHit.droneIndex {
                    applyDamage(to: drones[hitIdx], index: hitIdx, shieldDmg: 58.0 * weaponDamageMultiplier * dt, hullDmg: 26.0 * weaponDamageMultiplier * dt, playerWorldPos: playerWorldPos, preserveLock: true)
                } else if let astIdx = laserHit.asteroidIndex {
                    applyMiningLaser(to: asteroids[astIdx], index: astIdx, damage: 52.0 * weaponDamageMultiplier * dt, preserveLock: true)
                }
            } else {
                CockpitAudioManager.shared.playWeaponDryClick()
                laserVisualTimer = max(0.0, laserVisualTimer - dt)
                if laserVisualTimer <= 0.0 { leftLaserBeam?.isEnabled = false; rightLaserBeam?.isEnabled = false }
            }
        } else {
            laserVisualTimer = max(0.0, laserVisualTimer - dt)
            if laserVisualTimer <= 0.0 { leftLaserBeam?.isEnabled = false; rightLaserBeam?.isEnabled = false }
        }

        // Secondary Fire (LT): Gimballed Multi-Cannons (hull shredder, 60-round mag with auto-reload)
        if input.secondaryFireHeld {
            if cannonReloadTimer <= 0.0 && cannonAmmo > 0 && weaponCapacitor >= 2.0 {
                let aimDir = cannonHit.dir
                cannonVisualTimer = 0.05
                let tracerDist: Float = 38.0 + Float((Int(cannonCooldown * 1000) % 85))
                cannonTracerBolt?.position = playerLocal + aimDir * tracerDist
                cannonTracerBolt?.isEnabled = true

                if cannonCooldown <= 0.0 {
                    cannonCooldown = 0.115
                    weaponCapacitor = max(0.0, weaponCapacitor - 1.4)
                    cannonAmmo = max(0, cannonAmmo - 1)
                    if cannonAmmo == 0 { cannonReloadTimer = 2.2 }
                    CockpitAudioManager.shared.playCannonBurst()
                    ControllerHapticsManager.shared.playCannonThump()
                    lightImpact.impactOccurred(intensity: 0.65)

                    if let hitIdx = cannonHit.droneIndex {
                        applyDamage(to: drones[hitIdx], index: hitIdx, shieldDmg: 2.8 * weaponDamageMultiplier, hullDmg: 9.0 * weaponDamageMultiplier, playerWorldPos: playerWorldPos, preserveLock: true)
                    } else if let astIdx = cannonHit.asteroidIndex {
                        applyMiningLaser(to: asteroids[astIdx], index: astIdx, damage: 2.6 * weaponDamageMultiplier, preserveLock: true)
                    }
                }
            } else {
                CockpitAudioManager.shared.playWeaponDryClick()
                cannonVisualTimer = max(0.0, cannonVisualTimer - dt)
                if cannonVisualTimer <= 0.0 { cannonTracerBolt?.isEnabled = false }
            }
        } else {
            cannonVisualTimer = max(0.0, cannonVisualTimer - dt)
            if cannonVisualTimer <= 0.0 { cannonTracerBolt?.isEnabled = false }
        }
    }

    private func findBestTarget(forward: SIMD3<Float>, playerWorldPos: SIMD3<Double>, minDot: Float, droneRange: Float, astRange: Float) -> (dir: SIMD3<Float>, droneIndex: Int?, asteroidIndex: Int?) {
        var bestDir = forward
        var bestDrone: Int?
        var bestAst: Int?
        var bestDot = minDot
        for (idx, drone) in drones.enumerated() where drone.isAlive {
            let delta = drone.worldPosition - playerWorldPos
            let dist = Float(simd_length(delta))
            guard dist < droneRange && dist > 1.0 else { continue }
            let dir = SIMD3<Float>(Float(delta.x), Float(delta.y), Float(delta.z)) / dist
            let score = simd_dot(forward, dir) + (lockedDroneIndex == idx ? 0.035 : 0.0)
            if score > bestDot {
                bestDot = score
                bestDir = dir
                bestDrone = idx
                bestAst = nil
            }
        }
        if bestDrone == nil {
            for (idx, ast) in asteroids.enumerated() where ast.isIntact {
                let delta = ast.worldPosition - playerWorldPos
                let dist = Float(simd_length(delta))
                guard dist < astRange && dist > 1.0 else { continue }
                let dir = SIMD3<Float>(Float(delta.x), Float(delta.y), Float(delta.z)) / dist
                let score = simd_dot(forward, dir) + (lockedAsteroidIndex == idx ? 0.03 : 0.0)
                if score > bestDot {
                    bestDot = score
                    bestDir = dir
                    bestAst = idx
                }
            }
        }
        return (bestDir, bestDrone, bestAst)
    }

    private func stepPOIScans(dt: Float, playerWorldPos: SIMD3<Double>) {
        if !scannedNavBeacon {
            let d = simd_length(SIMD3<Double>(140.0, 110.0, -320.0) - playerWorldPos)
            if d < 220.0 {
                navBeaconScanProgress += dt
                if navBeaconScanProgress >= 2.5 {
                    scannedNavBeacon = true
                    CockpitAudioManager.shared.playTargetLock()
                    onPOIScanned?("NAV BEACON TELEMETRY", 4_500)
                }
            }
        }
        if !scannedDerelict {
            let d = simd_length(SIMD3<Double>(480.0, -75.0, -560.0) - playerWorldPos)
            if d < 220.0 {
                derelictScanProgress += dt
                if derelictScanProgress >= 2.5 {
                    scannedDerelict = true
                    CockpitAudioManager.shared.playTargetLock()
                    onPOIScanned?("DERELICT RELAY BLACK BOX", 6_500)
                }
            }
        }
    }

    private func applyDamage(to drone: CombatDroneInstance, index: Int, shieldDmg: Float, hullDmg: Float, playerWorldPos: SIMD3<Double>, preserveLock: Bool) {
        hitMarkerTimer = 0.18
        if !preserveLock || (lockedDroneIndex == nil && lockedAsteroidIndex == nil) {
            lockedDroneIndex = index
            lockedAsteroidIndex = nil
        }
        let scale: Float = drone.isBoss ? 0.55 : 1.0
        if drone.shields > 0.0 {
            lastHitWasShield = true
            drone.shields = max(0.0, drone.shields - shieldDmg * scale)
            drone.shieldHitFlashTimer = 0.20
            CockpitAudioManager.shared.playHitConfirm(shieldHit: true)
            if drone.shields <= 25.0 && drone.evadeTimer <= 0.0 && drone.strafeTimer <= 0.0 {
                drone.evadeTimer = 1.8
            }
        } else {
            lastHitWasShield = false
            let actualHullDmg = hullDmg * scale
            drone.hull = max(0.0, drone.hull - actualHullDmg)
            CockpitAudioManager.shared.playHitConfirm(shieldHit: false)

            // Real subsystem targeting damage routing (55% of hull damage hits targeted module!)
            if lockedDroneIndex == index {
                let subDmg = actualHullDmg * 0.55
                let subIdx = selectedSubsystemIndex % CombatDroneInstance.subsystems.count
                if subIdx == 1 && drone.shieldEmitterHP > 0 {
                    drone.shieldEmitterHP = max(0.0, drone.shieldEmitterHP - subDmg)
                    if drone.shieldEmitterHP <= 0 && (drone.notifiedDisabledFlags & 1) == 0 {
                        drone.notifiedDisabledFlags |= 1
                        onSubsystemDisabled?(drone.callsign, "SHIELD EMITTER")
                    }
                } else if subIdx == 2 && drone.thrusterHP > 0 {
                    drone.thrusterHP = max(0.0, drone.thrusterHP - subDmg)
                    if drone.thrusterHP <= 0 && (drone.notifiedDisabledFlags & 2) == 0 {
                        drone.notifiedDisabledFlags |= 2
                        onSubsystemDisabled?(drone.callsign, "VECTOR THRUSTERS")
                    }
                } else if subIdx == 3 && drone.weaponEmitterHP > 0 {
                    drone.weaponEmitterHP = max(0.0, drone.weaponEmitterHP - subDmg)
                    if drone.weaponEmitterHP <= 0 && (drone.notifiedDisabledFlags & 4) == 0 {
                        drone.notifiedDisabledFlags |= 4
                        onSubsystemDisabled?(drone.callsign, "PULSE EMITTER")
                    }
                }
            }

            if drone.hull <= 0.0 {
                let dist = simd_length(drone.worldPosition - playerWorldPos)
                drone.state = .destroyed
                drone.respawnTimer = drone.isBoss ? 22.0 : 12.0
                totalKills += 1
                CockpitAudioManager.shared.playExplosion(distanceMetres: dist)
                ControllerHapticsManager.shared.playExplosion(distanceMetres: dist)
                heavyImpact.impactOccurred()
                notifyHaptic.notificationOccurred(.success)
                spawnCanister(at: drone.worldPosition, commodityID: "salvage_core", label: "Ancient Salvage Core", isMiningOre: false)
                onDroneKilled?(drone.callsign, drone.isBoss)
            }
        }
    }

    private func applyMiningLaser(to asteroid: MineableAsteroidInstance, index: Int, damage: Float, preserveLock: Bool) {
        hitMarkerTimer = 0.16
        lastHitWasShield = false
        if !preserveLock || (lockedDroneIndex == nil && lockedAsteroidIndex == nil) {
            lockedAsteroidIndex = index
        }
        asteroid.integrity = max(0.0, asteroid.integrity - damage)

        if asteroid.integrity <= 50.0 && !asteroid.droppedHalfCanister {
            asteroid.droppedHalfCanister = true
            let offset = SIMD3<Double>(Double.random(in: -14...14), Double.random(in: -10...10), Double.random(in: -14...14))
            spawnCanister(at: asteroid.worldPosition + offset, commodityID: asteroid.commodityID, label: asteroid.commodityLabel, isMiningOre: true)
            CockpitAudioManager.shared.playAsteroidCrack()
            lightImpact.impactOccurred()
        }

        if asteroid.integrity <= 0.0 {
            asteroid.respawnTimer = 45.0
            asteroid.rootEntity.isEnabled = false
            let offset = SIMD3<Double>(Double.random(in: -12...12), Double.random(in: -8...8), Double.random(in: -12...12))
            spawnCanister(at: asteroid.worldPosition + offset, commodityID: asteroid.commodityID, label: asteroid.commodityLabel, isMiningOre: true)
            CockpitAudioManager.shared.playAsteroidShatter()
            heavyImpact.impactOccurred()
        }
    }

    private func stepSingleDrone(
        drone: CombatDroneInstance,
        dt: Float,
        playerWorldPos: SIMD3<Double>,
        originFrame: FloatingOriginFrame,
        shieldBonusMultiplier: Float
    ) {
        drone.aiClock += dt

        if drone.state == .destroyed {
            drone.respawnTimer -= dt
            drone.shieldBubbleEntity.isEnabled = false
            if drone.respawnTimer > (drone.isBoss ? 12.8 : 4.8) {
                let maxRespawn: Float = drone.isBoss ? 14.0 : 6.0
                let burstProgress = (maxRespawn - drone.respawnTimer) / 1.2
                drone.explosionEntity.isEnabled = true
                drone.explosionEntity.scale = SIMD3<Float>(repeating: 1.0 + burstProgress * 9.0)
            } else {
                drone.explosionEntity.isEnabled = false
                drone.rootEntity.isEnabled = false
            }

            if drone.respawnTimer <= 0.0 {
                drone.shields = 100.0
                drone.hull = 100.0
                drone.thrusterHP = 100.0
                drone.shieldEmitterHP = 100.0
                drone.weaponEmitterHP = 100.0
                drone.notifiedDisabledFlags = 0
                drone.state = .orbitPatrol
                drone.rootEntity.isEnabled = true
            }
            return
        }

        drone.explosionEntity.isEnabled = false
        drone.rootEntity.isEnabled = true

        drone.shieldHitFlashTimer = max(0.0, drone.shieldHitFlashTimer - dt)
        drone.shieldBubbleEntity.isEnabled = drone.shieldHitFlashTimer > 0.0
        if drone.shieldHitFlashTimer <= 0.0 && drone.shields < 100.0 && drone.shieldEmitterHP > 0.0 {
            drone.shields = min(100.0, drone.shields + 2.2 * dt)
        }

        // Drones keep fighting below 30% shields by alternating evade bursts & strafe runs!
        let distToPlayer = simd_length(playerWorldPos - drone.worldPosition)
        if drone.evadeTimer > 0.0 {
            drone.evadeTimer = max(0.0, drone.evadeTimer - dt)
            drone.state = .evadeWeave
            if drone.evadeTimer <= 0.0 { drone.strafeTimer = 3.0 }
        } else if drone.strafeTimer > 0.0 {
            drone.strafeTimer = max(0.0, drone.strafeTimer - dt)
            drone.state = distToPlayer < 520.0 ? .strafeAttack : .orbitPatrol
            if drone.strafeTimer <= 0.0 && drone.shields < 30.0 { drone.evadeTimer = 1.8 }
        } else if distToPlayer < 500.0 {
            drone.state = .strafeAttack
        } else {
            drone.state = .orbitPatrol
        }

        // Enemy Return Fire during Strafe Attack (< 460m); disabled weapon emitter cuts fire rate 55%
        drone.attackCooldown = max(0.0, drone.attackCooldown - dt)
        if drone.state == .strafeAttack && distToPlayer < 460.0 && drone.attackCooldown <= 0.0 {
            let weaponPenalty: Float = drone.weaponEmitterHP <= 0.0 ? 2.2 : 1.0
            drone.attackCooldown = (drone.isBoss ? 1.55 : 2.15) * weaponPenalty
            let playerLocal = originFrame.localPosition(for: playerWorldPos)
            let droneLocal = originFrame.localPosition(for: drone.worldPosition)
            let deltaLocal = playerLocal - droneLocal
            let len = max(1.0, simd_length(deltaLocal))
            let dirToPlayer = deltaLocal / len
            enemyLaserBolt?.position = (droneLocal + playerLocal) * 0.5
            enemyLaserBolt?.orientation = simd_quatf(from: SIMD3<Float>(0, 0, -1), to: dirToPlayer)
            enemyLaserBolt?.isEnabled = true
            enemyLaserTimer = 0.14

            let rawDamage: Float = drone.isBoss ? 12.5 : 7.5
            let mitigated = rawDamage * distributor.shieldDamageMitigation
            playerShieldHitTimer = 0.28
            shieldRegenDelayRemaining = 3.8

            if playerShields > 0.0 {
                playerShields = max(0.0, playerShields - mitigated)
                if playerShields <= 0.0 {
                    wasShieldOnline = false
                    CockpitAudioManager.shared.playShieldCollapse()
                    ControllerHapticsManager.shared.playHullImpact()
                } else {
                    CockpitAudioManager.shared.playShieldHit()
                    ControllerHapticsManager.shared.playShieldHit()
                }
            } else {
                CockpitAudioManager.shared.playHullWarning()
                ControllerHapticsManager.shared.playHullImpact()
                playerHull = max(0.0, playerHull - mitigated * 0.85)
                if playerHull <= 0.0 {
                    restorePlayerFull()
                    onPlayerDestroyedRescue?()
                }
            }
        }

        let t = drone.aiClock * 0.36 + drone.orbitPhaseOffset
        let speedScale: Float = drone.thrusterHP <= 0.0 ? 0.40 : 1.0
        let targetWorldPos: SIMD3<Double>
        let desiredSpeed: Float

        switch drone.state {
        case .orbitPatrol:
            targetWorldPos = drone.patrolCenter + SIMD3<Double>(
                Double(cos(t)) * 150.0,
                Double(sin(t * 1.1)) * 28.0,
                Double(sin(t)) * 150.0
            )
            desiredSpeed = 75.0 * speedScale

        case .strafeAttack:
            let strafeOffset = SIMD3<Double>(
                Double(cos(t * 1.15)) * 190.0,
                Double(sin(t * 1.4)) * 38.0,
                Double(sin(t * 1.15)) * 190.0
            )
            targetWorldPos = playerWorldPos + strafeOffset
            desiredSpeed = 94.0 * speedScale

        case .evadeWeave:
            let weaveOffset = SIMD3<Double>(
                Double(sin(t * 1.7)) * 220.0,
                Double(cos(t * 2.0)) * 60.0,
                Double(cos(t * 1.6)) * 220.0
            )
            targetWorldPos = drone.patrolCenter + weaveOffset
            desiredSpeed = 115.0 * speedScale

        case .destroyed:
            return
        }

        let toTarget = targetWorldPos - drone.worldPosition
        let dist = max(1.0, simd_length(toTarget))
        let dirDouble = toTarget / dist
        let desiredVel = SIMD3<Float>(Float(dirDouble.x), Float(dirDouble.y), Float(dirDouble.z)) * desiredSpeed

        drone.velocity += (desiredVel - drone.velocity) * min(1.0, dt * 2.2)
        drone.worldPosition += SIMD3<Double>(
            Double(drone.velocity.x) * Double(dt),
            Double(drone.velocity.y) * Double(dt),
            Double(drone.velocity.z) * Double(dt)
        )

        if simd_length_squared(drone.velocity) > 1.0 {
            let fwd = simd_normalize(drone.velocity)
            drone.orientation = simd_quatf(from: SIMD3<Float>(0, 0, -1), to: fwd)
        }

        drone.rootEntity.components.set(WorldPositionComponent(drone.worldPosition))
        drone.rootEntity.position = originFrame.localPosition(for: drone.worldPosition)
        drone.rootEntity.orientation = drone.orientation
    }

    func selectTargetNearestBoresight(playerWorldPos: SIMD3<Double>, playerOrientation: simd_quatf) {
        let forward = playerOrientation.act(SIMD3<Float>(0, 0, -1))
        var bestIndex: Int?
        var bestDot: Float = -2.0

        for (idx, drone) in drones.enumerated() where drone.isAlive {
            let delta = drone.worldPosition - playerWorldPos
            let dist = max(1.0, Float(simd_length(delta)))
            let dir = SIMD3<Float>(Float(delta.x), Float(delta.y), Float(delta.z)) / dist
            let dot = simd_dot(forward, dir)
            if dot > bestDot {
                bestDot = dot
                bestIndex = idx
            }
        }
        lockedDroneIndex = bestIndex
        lockedAsteroidIndex = nil
    }

    func cycleNextTarget() {
        let aliveIndices = drones.enumerated().compactMap { $0.element.isAlive ? $0.offset : nil }
        guard !aliveIndices.isEmpty else {
            lockedDroneIndex = nil
            return
        }
        if let current = lockedDroneIndex, let pos = aliveIndices.firstIndex(of: current) {
            lockedDroneIndex = aliveIndices[(pos + 1) % aliveIndices.count]
        } else {
            lockedDroneIndex = aliveIndices[0]
        }
        lockedAsteroidIndex = nil
        CockpitAudioManager.shared.playTargetLock()
        lightImpact.impactOccurred()
    }

    /// Builds the live distance-sorted EVE Tactical Overview contact list across all local entities!
    func buildOverviewContacts(
        playerWorldPos: SIMD3<Double>,
        localWaypoints: [NavigationWaypoint]
    ) -> [OverviewContactItem] {
        var list: [OverviewContactItem] = []

        // 1. Active Loot & Ore Canisters (highest priority for quick tractoring)
        for can in canisters where can.isActive {
            let d = simd_length(can.worldPosition - playerWorldPos)
            list.append(
                OverviewContactItem(
                    id: can.id,
                    name: can.label.uppercased(),
                    typeBadge: can.isMiningOre ? "ORE CANISTER" : "SALVAGE CAN",
                    category: .miningLoot,
                    distanceMetres: d,
                    distanceText: NavigationWaypointManager.formatDistance(d),
                    worldPosition: can.worldPosition,
                    isHostile: false,
                    isCanister: true,
                    isAsteroid: false,
                    isStation: false,
                    droneIndex: nil,
                    waypointID: nil
                )
            )
        }

        // 2. Hostile Pirates
        for (idx, drone) in drones.enumerated() where drone.isAlive {
            let d = simd_length(drone.worldPosition - playerWorldPos)
            list.append(
                OverviewContactItem(
                    id: drone.id,
                    name: drone.callsign,
                    typeBadge: drone.isBoss ? "BOSS +25K CR" : "WANTED +12.5K",
                    category: .hostiles,
                    distanceMetres: d,
                    distanceText: NavigationWaypointManager.formatDistance(d),
                    worldPosition: drone.worldPosition,
                    isHostile: true,
                    isCanister: false,
                    isAsteroid: false,
                    isStation: false,
                    droneIndex: idx,
                    waypointID: nil
                )
            )
        }

        // 3. Mineable Asteroids (nearest 5 intact rocks)
        let sortedAsteroids = asteroids.filter(\.isIntact).sorted {
            simd_length($0.worldPosition - playerWorldPos) < simd_length($1.worldPosition - playerWorldPos)
        }
        for ast in sortedAsteroids.prefix(5) {
            let d = simd_length(ast.worldPosition - playerWorldPos)
            list.append(
                OverviewContactItem(
                    id: ast.id,
                    name: ast.name,
                    typeBadge: "ASTEROID \(Int(ast.integrity))%",
                    category: .miningLoot,
                    distanceMetres: d,
                    distanceText: NavigationWaypointManager.formatDistance(d),
                    worldPosition: ast.worldPosition,
                    isHostile: false,
                    isCanister: false,
                    isAsteroid: true,
                    isStation: false,
                    droneIndex: nil,
                    waypointID: nil
                )
            )
        }

        // 4. Local Sector Waypoints (Station, Belt, HazRES, Hulk, Nav Beacon, USS)
        for wp in localWaypoints {
            let d = simd_length(wp.worldPosition - playerWorldPos)
            list.append(
                OverviewContactItem(
                    id: wp.id,
                    name: wp.name.uppercased(),
                    typeBadge: wp.kind.rawValue,
                    category: .navTraffic,
                    distanceMetres: d,
                    distanceText: NavigationWaypointManager.formatDistance(d),
                    worldPosition: wp.worldPosition,
                    isHostile: false,
                    isCanister: false,
                    isAsteroid: false,
                    isStation: wp.kind == .station,
                    droneIndex: nil,
                    waypointID: wp.id
                )
            )
        }

        // 5. Friendly AI Traffic
        for ship in friendlyShips {
            let d = simd_length(ship.worldPosition - playerWorldPos)
            list.append(
                OverviewContactItem(
                    id: ship.id,
                    name: ship.callsign,
                    typeBadge: ship.roleBadge,
                    category: .navTraffic,
                    distanceMetres: d,
                    distanceText: NavigationWaypointManager.formatDistance(d),
                    worldPosition: ship.worldPosition,
                    isHostile: false,
                    isCanister: false,
                    isAsteroid: false,
                    isStation: false,
                    droneIndex: nil,
                    waypointID: nil
                )
            )
        }

        return list.sorted { $0.distanceMetres < $1.distanceMetres }
    }
}
