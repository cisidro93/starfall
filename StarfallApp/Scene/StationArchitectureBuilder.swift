import Foundation
import RealityKit
import UIKit
import simd
import StarfallGalaxy

@MainActor
enum StationArchitectureBuilder {

    // MARK: - Gagarin Gateway Ring Station

    static func makeRingStationEntity(
        name: String,
        worldPosition: SIMD3<Double>
    ) -> (Entity, Entity) {
        let stationRoot = Entity()
        stationRoot.name = name
        stationRoot.components.set(WorldPositionComponent(worldPosition))

        let rotatingWheel = Entity()
        rotatingWheel.name = "RotatingHabitatWheel"
        stationRoot.addChild(rotatingWheel)

        var hullSteel = SimpleMaterial()
        if let hullTex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating") {
            hullSteel.color = .init(tint: UIColor(red: 0.75, green: 0.80, blue: 0.88, alpha: 1.0), texture: .init(hullTex))
        } else {
            hullSteel.color = .init(tint: UIColor(red: 0.24, green: 0.27, blue: 0.32, alpha: 1.0))
        }
        hullSteel.roughness = .init(floatLiteral: 0.40)
        hullSteel.metallic = .init(floatLiteral: 0.85)

        var darkArmor = SimpleMaterial()
        if let hullTex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating") {
            darkArmor.color = .init(tint: UIColor(red: 0.42, green: 0.46, blue: 0.54, alpha: 1.0), texture: .init(hullTex))
        } else {
            darkArmor.color = .init(tint: UIColor(red: 0.13, green: 0.15, blue: 0.19, alpha: 1.0))
        }
        darkArmor.roughness = .init(floatLiteral: 0.52)
        darkArmor.metallic = .init(floatLiteral: 0.85)
        let goldAccent = SimpleMaterial(
            color: UIColor(red: 0.86, green: 0.62, blue: 0.28, alpha: 1.0),
            roughness: 0.28,
            isMetallic: true
        )
        let windowGlow = UnlitMaterial(color: UIColor(red: 1.0, green: 0.88, blue: 0.65, alpha: 1.0))
        let dockSlotGlow = UnlitMaterial(color: UIColor(red: 0.18, green: 0.88, blue: 1.0, alpha: 1.0))
        let greenNav = UnlitMaterial(color: UIColor(red: 0.20, green: 0.95, blue: 0.45, alpha: 1.0))
        let redNav = UnlitMaterial(color: UIColor(red: 1.00, green: 0.25, blue: 0.25, alpha: 1.0))

        let coreBodyMesh = MeshResource.generateBox(size: SIMD3<Float>(54.0, 54.0, 96.0), cornerRadius: 12.0)
        let coreBody = ModelEntity(mesh: coreBodyMesh, materials: [darkArmor])
        rotatingWheel.addChild(coreBody)

        let slotFrameMesh = MeshResource.generateBox(size: SIMD3<Float>(28.0, 10.0, 2.5), cornerRadius: 1.0)
        let slotFrame = ModelEntity(mesh: slotFrameMesh, materials: [goldAccent])
        slotFrame.position = SIMD3<Float>(0.0, 0.0, 48.0)
        rotatingWheel.addChild(slotFrame)

        let slotInteriorMesh = MeshResource.generateBox(size: SIMD3<Float>(24.0, 6.8, 3.2))
        let slotInterior = ModelEntity(mesh: slotInteriorMesh, materials: [dockSlotGlow])
        slotInterior.position = SIMD3<Float>(0.0, 0.0, 48.2)
        rotatingWheel.addChild(slotInterior)

        let beaconMesh = MeshResource.generateSphere(radius: 1.4)
        let leftBeacon = ModelEntity(mesh: beaconMesh, materials: [redNav])
        leftBeacon.position = SIMD3<Float>(-16.5, 0.0, 49.0)
        rotatingWheel.addChild(leftBeacon)

        let rightBeacon = ModelEntity(mesh: beaconMesh, materials: [greenNav])
        rightBeacon.position = SIMD3<Float>(16.5, 0.0, 49.0)
        rotatingWheel.addChild(rightBeacon)

        let ringRadius: Float = 155.0
        let spokeLength: Float = ringRadius * 2.0 - 16.0
        let spokeMesh = MeshResource.generateBox(size: SIMD3<Float>(8.0, spokeLength, 10.0), cornerRadius: 1.5)
        for s in 0..<2 {
            let angle = Float(s) * (.pi * 0.5)
            let spoke = ModelEntity(mesh: spokeMesh, materials: [hullSteel])
            spoke.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 0, 1))
            rotatingWheel.addChild(spoke)
        }

        let segmentCount = 16
        let chordLength = 2.0 * ringRadius * sin(.pi / Float(segmentCount)) * 1.06
        let segMesh = MeshResource.generateBox(size: SIMD3<Float>(chordLength, 22.0, 34.0), cornerRadius: 3.5)
        let winMesh = MeshResource.generateBox(size: SIMD3<Float>(chordLength * 0.78, 2.2, 8.0))
        let trimSegMesh = MeshResource.generateBox(size: SIMD3<Float>(chordLength * 0.92, 2.5, 36.0))

        for i in 0..<segmentCount {
            let theta = (Float(i) / Float(segmentCount)) * 2.0 * .pi
            let x = cos(theta) * ringRadius
            let y = sin(theta) * ringRadius

            let seg = ModelEntity(mesh: segMesh, materials: [hullSteel])
            seg.position = SIMD3<Float>(x, y, 0.0)
            seg.orientation = simd_quatf(angle: theta + .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
            rotatingWheel.addChild(seg)

            let winR = ringRadius - 11.2
            let win = ModelEntity(mesh: winMesh, materials: [windowGlow])
            win.position = SIMD3<Float>(cos(theta) * winR, sin(theta) * winR, 0.0)
            win.orientation = simd_quatf(angle: theta + .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
            rotatingWheel.addChild(win)

            if i % 2 == 0 {
                let trim = ModelEntity(mesh: trimSegMesh, materials: [goldAccent])
                trim.position = SIMD3<Float>(x, y, 0.0)
                trim.orientation = simd_quatf(angle: theta + .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
                rotatingWheel.addChild(trim)
            }
        }

        return (stationRoot, rotatingWheel)
    }

    static func makeApproachBuoys(into root: Entity, stationWorldPos: SIMD3<Double>) {
        let buoyMat = UnlitMaterial(color: UIColor(red: 0.18, green: 0.90, blue: 0.75, alpha: 1.0))
        let buoyMesh = MeshResource.generateSphere(radius: 1.1)

        for idx in 0..<5 {
            let zWorld = -220.0 - Double(idx) * 130.0
            for side in [-1.0, 1.0] {
                let buoy = ModelEntity(mesh: buoyMesh, materials: [buoyMat])
                buoy.name = "ApproachBuoy_\(idx)_\(side < 0 ? "L" : "R")"
                buoy.components.set(
                    WorldPositionComponent(
                        x: stationWorldPos.x + side * 32.0,
                        y: stationWorldPos.y,
                        z: zWorld
                    )
                )
                root.addChild(buoy)
            }
        }
    }

    static func makeSpaceDustPool(
        into root: Entity,
        count: Int,
        seed: UInt64
    ) -> ([Entity], [SIMD3<Float>]) {
        var rng = SplitMix64(seed: seed ^ 0xD057_F1E1)
        let dustMesh = MeshResource.generateSphere(radius: 0.075)
        var dustMat = UnlitMaterial(color: UIColor(red: 0.72, green: 0.88, blue: 1.0, alpha: 1.0))
        dustMat.blending = .transparent(opacity: .init(floatLiteral: 0.55))

        var entities: [Entity] = []
        var offsets: [SIMD3<Float>] = []
        entities.reserveCapacity(count)
        offsets.reserveCapacity(count)

        for i in 0..<count {
            let offset = SIMD3<Float>(
                Float(rng.uniform(-70.0, 70.0)),
                Float(rng.uniform(-70.0, 70.0)),
                Float(rng.uniform(-70.0, 70.0))
            )
            let mote = ModelEntity(mesh: dustMesh, materials: [dustMat])
            mote.name = "SpaceDust_\(i)"
            mote.position = offset
            root.addChild(mote)
            entities.append(mote)
            offsets.append(offset)
        }

        return (entities, offsets)
    }
}
