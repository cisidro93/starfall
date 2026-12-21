import Foundation
import RealityKit
import UIKit
import simd

@MainActor
enum CombatEntityBuilder {

    // MARK: - 3D Entity Builders

    static func makeDroneEntity(name: String, isBoss: Bool) -> (Entity, ModelEntity, ModelEntity) {
        let root = Entity()
        root.name = name
        root.scale = SIMD3<Float>(repeating: isBoss ? 3.1 : 2.2)

        let shieldMesh = MeshResource.generateSphere(radius: 4.8)
        var shieldMat = UnlitMaterial(color: UIColor(red: 0.15, green: 0.85, blue: 1.0, alpha: 1.0))
        shieldMat.blending = .transparent(opacity: .init(floatLiteral: 0.38))
        let shieldSphere = ModelEntity(mesh: shieldMesh, materials: [shieldMat])
        shieldSphere.isEnabled = false
        root.addChild(shieldSphere)

        let expMesh = MeshResource.generateSphere(radius: 2.0)
        var expMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.55, blue: 0.12, alpha: 1.0))
        expMat.blending = .transparent(opacity: .init(floatLiteral: 0.78))
        let expSphere = ModelEntity(mesh: expMesh, materials: [expMat])
        expSphere.isEnabled = false
        root.addChild(expSphere)

        if let droneModel = StarfallAssetLoader.clone(named: isBoss ? "drone_dread" : "drone_raider") {
            root.addChild(droneModel)
            return (root, shieldSphere, expSphere)
        }

        var armorMat = SimpleMaterial()
        let baseDroneTint = isBoss
            ? UIColor(red: 0.56, green: 0.24, blue: 0.28, alpha: 1.0)
            : UIColor(red: 0.58, green: 0.64, blue: 0.75, alpha: 1.0)
        if let hullTex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating") {
            armorMat.color = .init(tint: baseDroneTint, texture: .init(hullTex))
        } else {
            armorMat.color = .init(tint: baseDroneTint)
        }
        armorMat.roughness = .init(floatLiteral: 0.32)
        armorMat.metallic = .init(floatLiteral: 0.85)
        let crimsonMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.22, blue: 0.18, alpha: 1.0))
        let amberMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.65, blue: 0.15, alpha: 1.0))

        let coreMesh = MeshResource.generateBox(size: SIMD3<Float>(2.6, 1.2, 5.2), cornerRadius: 0.35)
        let core = ModelEntity(mesh: coreMesh, materials: [armorMat])
        root.addChild(core)

        let wingMesh = MeshResource.generateBox(size: SIMD3<Float>(8.0, 0.26, 2.4), cornerRadius: 0.10)
        let wings = ModelEntity(mesh: wingMesh, materials: [armorMat])
        wings.position = SIMD3<Float>(0, 0, 0.3)
        root.addChild(wings)

        let tipMesh = MeshResource.generateSphere(radius: 0.42)
        let leftTip = ModelEntity(mesh: tipMesh, materials: [amberMat])
        leftTip.position = SIMD3<Float>(-4.0, 0, 0.3)
        root.addChild(leftTip)

        let rightTip = ModelEntity(mesh: tipMesh, materials: [amberMat])
        rightTip.position = SIMD3<Float>(4.0, 0, 0.3)
        root.addChild(rightTip)

        let eyeMesh = MeshResource.generateSphere(radius: 0.72)
        let eye = ModelEntity(mesh: eyeMesh, materials: [crimsonMat])
        eye.position = SIMD3<Float>(0, 0.18, -2.3)
        root.addChild(eye)

        let thrusterGlow = ModelEntity(mesh: eyeMesh, materials: [crimsonMat])
        thrusterGlow.position = SIMD3<Float>(0, 0.0, 2.7)
        root.addChild(thrusterGlow)

        return (root, shieldSphere, expSphere)
    }

    static func makeFriendlyShipEntity(name: String, accentColor: UIColor, scale: Float) -> Entity {
        let root = Entity()
        root.name = name
        root.scale = SIMD3<Float>(repeating: scale)

        let upperName = name.uppercased()
        let friendlyAsset: String
        let childScale: Float
        if upperName.contains("BARGE") {
            friendlyAsset = "ship_atlas"
            childScale = 0.85
        } else if upperName.contains("AUTH") {
            friendlyAsset = "ship_viper"
            childScale = 0.90
        } else {
            friendlyAsset = "freighter_hauler"
            childScale = 0.58
        }
        if let shipModel = StarfallAssetLoader.clone(named: friendlyAsset) {
            shipModel.scale = SIMD3<Float>(repeating: childScale)
            root.addChild(shipModel)
            return root
        }

        var hullMat = SimpleMaterial()
        if let hullTex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating") {
            hullMat.color = .init(tint: UIColor(red: 0.65, green: 0.76, blue: 0.88, alpha: 1.0), texture: .init(hullTex))
        } else {
            hullMat.color = .init(tint: UIColor(red: 0.24, green: 0.30, blue: 0.38, alpha: 1.0))
        }
        hullMat.roughness = .init(floatLiteral: 0.35)
        hullMat.metallic = .init(floatLiteral: 0.85)
        let glowMat = UnlitMaterial(color: accentColor)

        let hullMesh = MeshResource.generateBox(size: SIMD3<Float>(3.2, 1.6, 6.8), cornerRadius: 0.45)
        let hull = ModelEntity(mesh: hullMesh, materials: [hullMat])
        root.addChild(hull)

        let wingMesh = MeshResource.generateBox(size: SIMD3<Float>(6.5, 0.3, 2.2), cornerRadius: 0.12)
        let wing = ModelEntity(mesh: wingMesh, materials: [hullMat])
        root.addChild(wing)

        let strobeMesh = MeshResource.generateSphere(radius: 0.55)
        let leftStrobe = ModelEntity(mesh: strobeMesh, materials: [glowMat])
        leftStrobe.position = SIMD3<Float>(-3.2, 0.0, 0.0)
        root.addChild(leftStrobe)

        let rightStrobe = ModelEntity(mesh: strobeMesh, materials: [glowMat])
        rightStrobe.position = SIMD3<Float>(3.2, 0.0, 0.0)
        root.addChild(rightStrobe)

        let engineGlow = ModelEntity(mesh: strobeMesh, materials: [glowMat])
        engineGlow.position = SIMD3<Float>(0.0, 0.0, 3.5)
        root.addChild(engineGlow)

        return root
    }

    static func makeAsteroidEntity(name: String, radius: Float, veinColor: UIColor, commodityID: String = "") -> Entity {
        let root = Entity()
        root.name = name

        let astAsset: String
        if commodityID == "painite_ore" || name.uppercased().contains("CRYSTAL") {
            astAsset = "asteroid_crystal"
        } else if commodityID == "void_opals" || name.uppercased().contains("OPAL") || name.uppercased().contains("MOTHERLODE") {
            astAsset = "asteroid_opal"
        } else {
            astAsset = "asteroid_titanium"
        }
        if let rockModel = StarfallAssetLoader.clone(named: astAsset) {
            rockModel.scale = SIMD3<Float>(repeating: radius)
            root.addChild(rockModel)
            return root
        }

        var rockMat = SimpleMaterial()
        if let rockTex = SolSceneBuilder.loadAssetTexture("tex_moon_cratered") {
            rockMat.color = .init(tint: UIColor(red: 0.72, green: 0.68, blue: 0.64, alpha: 1.0), texture: .init(rockTex))
        } else {
            rockMat.color = .init(tint: UIColor(red: 0.32, green: 0.30, blue: 0.28, alpha: 1.0))
        }
        rockMat.roughness = .init(floatLiteral: 0.88)
        rockMat.metallic = .init(floatLiteral: 0.05)
        let crystalMat = UnlitMaterial(color: veinColor)

        let mainMesh = MeshResource.generateBox(
            size: SIMD3<Float>(radius * 1.6, radius * 1.2, radius * 1.4),
            cornerRadius: radius * 0.42
        )
        let mainRock = ModelEntity(mesh: mainMesh, materials: [rockMat])
        root.addChild(mainRock)

        let subMesh = MeshResource.generateBox(
            size: SIMD3<Float>(radius * 1.1, radius * 1.5, radius * 1.1),
            cornerRadius: radius * 0.35
        )
        let subRock = ModelEntity(mesh: subMesh, materials: [rockMat])
        subRock.orientation = simd_quatf(angle: 0.65, axis: simd_normalize(SIMD3<Float>(1, 1, 0.5)))
        root.addChild(subRock)

        // Glowing mineral crystal nodes on surface so mineable rocks stand out visually
        let crystalMesh = MeshResource.generateSphere(radius: radius * 0.32)
        let nodeA = ModelEntity(mesh: crystalMesh, materials: [crystalMat])
        nodeA.position = SIMD3<Float>(radius * 0.65, radius * 0.35, 0)
        root.addChild(nodeA)

        let nodeB = ModelEntity(mesh: crystalMesh, materials: [crystalMat])
        nodeB.position = SIMD3<Float>(-radius * 0.55, -radius * 0.30, radius * 0.45)
        root.addChild(nodeB)

        return root
    }

    static func makeCanisterEntity(name: String) -> Entity {
        let root = Entity()
        root.name = name

        if let canModel = StarfallAssetLoader.clone(named: "loot_canister") {
            root.addChild(canModel)
            return root
        }

        let coreGlow = UnlitMaterial(color: UIColor(red: 0.20, green: 1.00, blue: 0.78, alpha: 1.0))
        let frameMat = SimpleMaterial(
            color: UIColor(red: 0.92, green: 0.72, blue: 0.22, alpha: 1.0),
            roughness: 0.25,
            isMetallic: true
        )

        let bodyMesh = MeshResource.generateBox(size: SIMD3<Float>(2.2, 2.2, 3.8), cornerRadius: 0.6)
        let body = ModelEntity(mesh: bodyMesh, materials: [frameMat])
        root.addChild(body)

        let beaconMesh = MeshResource.generateSphere(radius: 1.6)
        let beacon = ModelEntity(mesh: beaconMesh, materials: [coreGlow])
        root.addChild(beacon)

        return root
    }

    static func makeDerelictRelayHulkEntity(worldPosition: SIMD3<Double>) -> Entity {
        let hulkRoot = Entity()
        hulkRoot.name = "ForsakenRelayHulk"
        hulkRoot.components.set(WorldPositionComponent(worldPosition))

        if let relayModel = StarfallAssetLoader.clone(named: "derelict_relay") {
            hulkRoot.addChild(relayModel)
            return hulkRoot
        }

        let rustedHull = SimpleMaterial(
            color: UIColor(red: 0.30, green: 0.25, blue: 0.22, alpha: 1.0),
            roughness: 0.72,
            isMetallic: true
        )
        let brokenPanel = SimpleMaterial(
            color: UIColor(red: 0.15, green: 0.22, blue: 0.34, alpha: 1.0),
            roughness: 0.45,
            isMetallic: true
        )
        let beaconGlow = UnlitMaterial(color: UIColor(red: 0.20, green: 0.95, blue: 0.82, alpha: 1.0))

        let spineMesh = MeshResource.generateBox(size: SIMD3<Float>(8.0, 8.0, 46.0), cornerRadius: 1.0)
        let spine = ModelEntity(mesh: spineMesh, materials: [rustedHull])
        spine.orientation = simd_quatf(angle: 0.35, axis: simd_normalize(SIMD3<Float>(1, 0.5, 0.2)))
        hulkRoot.addChild(spine)

        let panelMesh = MeshResource.generateBox(size: SIMD3<Float>(38.0, 0.6, 12.0))
        let panelA = ModelEntity(mesh: panelMesh, materials: [brokenPanel])
        panelA.position = SIMD3<Float>(-14.0, 4.0, -6.0)
        panelA.orientation = simd_quatf(angle: -0.42, axis: SIMD3<Float>(0, 1, 1))
        hulkRoot.addChild(panelA)

        let panelB = ModelEntity(mesh: panelMesh, materials: [brokenPanel])
        panelB.position = SIMD3<Float>(16.0, -5.0, 8.0)
        panelB.orientation = simd_quatf(angle: 0.55, axis: SIMD3<Float>(1, 0, 1))
        hulkRoot.addChild(panelB)

        let beaconMesh = MeshResource.generateSphere(radius: 1.8)
        let beacon = ModelEntity(mesh: beaconMesh, materials: [beaconGlow])
        beacon.position = SIMD3<Float>(0, 6.0, 0)
        hulkRoot.addChild(beacon)

        return hulkRoot
    }

    static func makeNavBeaconEntity(worldPosition: SIMD3<Double>) -> Entity {
        let root = Entity()
        root.name = "EarthOrbitalNavBeacon"
        root.components.set(WorldPositionComponent(worldPosition))

        if let beaconModel = StarfallAssetLoader.clone(named: "nav_beacon") {
            root.addChild(beaconModel)
            return root
        }

        let goldMat = SimpleMaterial(
            color: UIColor(red: 0.90, green: 0.68, blue: 0.25, alpha: 1.0),
            roughness: 0.25,
            isMetallic: true
        )
        let cyanGlow = UnlitMaterial(color: UIColor(red: 0.15, green: 0.92, blue: 1.0, alpha: 1.0))

        let pylonMesh = MeshResource.generateBox(size: SIMD3<Float>(1.4, 9.0, 1.4), cornerRadius: 0.3)
        let pylon = ModelEntity(mesh: pylonMesh, materials: [goldMat])
        root.addChild(pylon)

        let coreMesh = MeshResource.generateSphere(radius: 1.6)
        let core = ModelEntity(mesh: coreMesh, materials: [cyanGlow])
        root.addChild(core)

        return root
    }
}
