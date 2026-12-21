import Foundation
import RealityKit
import UIKit
import simd
import StarfallGalaxy

@MainActor
enum StationArchitectureBuilder {

    private struct StationMaterials {
        let titaniumArmor: PhysicallyBasedMaterial
        let gunmetalHull: PhysicallyBasedMaterial
        let trussCarbon: PhysicallyBasedMaterial
        let radiatorCopper: PhysicallyBasedMaterial
        let hazardOchre: PhysicallyBasedMaterial
        let windowWarm: UnlitMaterial
        let windowCool: UnlitMaterial
        let dockField: UnlitMaterial
        let portVermilion: UnlitMaterial
        let stbdJade: UnlitMaterial
        let cautionAmber: UnlitMaterial
        let deckLightIce: UnlitMaterial
    }

    // MARK: - Industrial Centrifuge Ring Station

    static func makeRingStationEntity(name: String, worldPosition: SIMD3<Double>) -> (Entity, Entity) {
        let stationRoot = Entity()
        stationRoot.name = name
        stationRoot.components.set(WorldPositionComponent(worldPosition))

        let rotatingWheel = Entity()
        rotatingWheel.name = "RotatingHabitatWheel"
        stationRoot.addChild(rotatingWheel)

        if let stationModel = StarfallAssetLoader.clone(named: "station_gagarin") {
            rotatingWheel.addChild(stationModel)
            return (stationRoot, rotatingWheel)
        }

        let mats = makeStationMaterials()
        buildCentralCoreAndSpine(into: rotatingWheel, mats: mats)
        buildDockingApertureBay(into: rotatingWheel, mats: mats)
        buildAftEngineeringAndRadiators(into: rotatingWheel, mats: mats)
        buildCommsSpireAndSensors(into: rotatingWheel, mats: mats)
        buildHabitatCentrifugeRing(into: rotatingWheel, mats: mats)
        return (stationRoot, rotatingWheel)
    }

    // MARK: - Industrial Approach-Corridor Beacon Pylons

    @discardableResult
    static func makeApproachBuoys(into root: Entity, stationWorldPos: SIMD3<Double>) -> [Entity] {
        var created: [Entity] = []
        let mats = makeStationMaterials()
        let spineMesh = MeshResource.generateBox(size: SIMD3<Float>(0.55, 5.4, 0.55), cornerRadius: 0.08)
        let capMesh = MeshResource.generateBox(size: SIMD3<Float>(1.35, 0.48, 1.35), cornerRadius: 0.12)
        let collarMesh = MeshResource.generateBox(size: SIMD3<Float>(1.05, 0.52, 1.05), cornerRadius: 0.08)
        let lensMesh = MeshResource.generateBox(size: SIMD3<Float>(0.92, 1.55, 0.92), cornerRadius: 0.10)
        let pipMesh = MeshResource.generateBox(size: SIMD3<Float>(0.34, 0.34, 1.48), cornerRadius: 0.05)

        for idx in 0..<5 {
            let zWorld = -220.0 - Double(idx) * 130.0
            for side in [-1.0, 1.0] {
                let isPort = side < 0.0
                let pylon = Entity()
                pylon.name = "ApproachBuoy_\(idx)_\(isPort ? "L" : "R")"
                pylon.components.set(WorldPositionComponent(x: stationWorldPos.x + side * 32.0, y: stationWorldPos.y, z: zWorld))

                pylon.addChild(ModelEntity(mesh: spineMesh, materials: [mats.trussCarbon]))
                for capY in [-2.65 as Float, 2.65 as Float] {
                    let cap = ModelEntity(mesh: capMesh, materials: [mats.gunmetalHull])
                    cap.position = SIMD3<Float>(0, capY, 0)
                    pylon.addChild(cap)
                }
                for collarY in [-1.15 as Float, 1.15 as Float] {
                    let collar = ModelEntity(mesh: collarMesh, materials: [mats.hazardOchre])
                    collar.position = SIMD3<Float>(0, collarY, 0)
                    pylon.addChild(collar)
                }
                pylon.addChild(ModelEntity(mesh: lensMesh, materials: [isPort ? mats.portVermilion : mats.stbdJade]))
                pylon.addChild(ModelEntity(mesh: pipMesh, materials: [mats.deckLightIce]))
                root.addChild(pylon)
                created.append(pylon)
            }
        }
        return created
    }

    // MARK: - Subtle Ice-White / Steel Space Dust Motes

    static func makeSpaceDustPool(into root: Entity, count: Int, seed: UInt64) -> ([Entity], [SIMD3<Float>]) {
        var rng = SplitMix64(seed: seed ^ 0xD057_F1E1)
        let dustMesh = MeshResource.generateSphere(radius: 0.048)
        var dustMat = UnlitMaterial(color: UIColor(red: 0.84, green: 0.89, blue: 0.95, alpha: 1.0))
        dustMat.blending = .transparent(opacity: .init(floatLiteral: 0.42))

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

    // MARK: - Station Sub-Assemblies

    private static func buildCentralCoreAndSpine(into parent: Entity, mats: StationMaterials) {
        let coreHull = ModelEntity(
            mesh: MeshResource.generateBox(size: SIMD3<Float>(52.0, 52.0, 92.0), cornerRadius: 10.0),
            materials: [mats.gunmetalHull]
        )
        parent.addChild(coreHull)

        let zAxisQuat = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        let collarMesh = MeshResource.generateCylinder(height: 11.0, radius: 31.5)
        for zPos in [-34.0 as Float, 34.0 as Float] {
            let collar = ModelEntity(mesh: collarMesh, materials: [mats.titaniumArmor])
            collar.position = SIMD3<Float>(0, 0, zPos)
            collar.orientation = zAxisQuat
            parent.addChild(collar)
        }

        let ribMesh = MeshResource.generateBox(size: SIMD3<Float>(3.2, 5.2, 86.0), cornerRadius: 0.6)
        for i in 0..<8 {
            let theta = Float(i) * (.pi * 0.25)
            let rib = ModelEntity(mesh: ribMesh, materials: [mats.trussCarbon])
            rib.position = SIMD3<Float>(cos(theta) * 27.2, sin(theta) * 27.2, 0.0)
            rib.orientation = simd_quatf(angle: theta, axis: SIMD3<Float>(0, 0, 1))
            parent.addChild(rib)
        }
    }

    private static func buildDockingApertureBay(into parent: Entity, mats: StationMaterials) {
        // Deep recessed docking throat behind the mouth at z = +48 (matches approach trigger).
        let throat = ModelEntity(mesh: MeshResource.generateBox(size: SIMD3<Float>(24.5, 7.6, 11.0)), materials: [mats.trussCarbon])
        throat.position = SIMD3<Float>(0.0, 0.0, 42.6)
        parent.addChild(throat)

        let field = ModelEntity(mesh: MeshResource.generateBox(size: SIMD3<Float>(23.2, 6.2, 0.45)), materials: [mats.dockField])
        field.position = SIMD3<Float>(0.0, 0.0, 47.1)
        parent.addChild(field)

        let horizLintelMesh = MeshResource.generateBox(size: SIMD3<Float>(33.0, 3.2, 5.2), cornerRadius: 0.6)
        let vertLintelMesh = MeshResource.generateBox(size: SIMD3<Float>(3.4, 13.6, 5.2), cornerRadius: 0.6)
        for y in [-5.2 as Float, 5.2 as Float] {
            let lintel = ModelEntity(mesh: horizLintelMesh, materials: [mats.gunmetalHull])
            lintel.position = SIMD3<Float>(0, y, 48.0)
            parent.addChild(lintel)
        }
        for x in [-14.8 as Float, 14.8 as Float] {
            let lintel = ModelEntity(mesh: vertLintelMesh, materials: [mats.gunmetalHull])
            lintel.position = SIMD3<Float>(x, 0, 48.0)
            parent.addChild(lintel)
        }

        // Industrial ochre hazard framing rails + interior deck guide strips.
        let hazardRailMesh = MeshResource.generateBox(size: SIMD3<Float>(28.0, 1.05, 1.4), cornerRadius: 0.2)
        let deckStripMesh = MeshResource.generateBox(size: SIMD3<Float>(21.5, 0.36, 0.36))
        for y in [-3.95 as Float, 3.95 as Float] {
            let rail = ModelEntity(mesh: hazardRailMesh, materials: [mats.hazardOchre])
            rail.position = SIMD3<Float>(0, y, 50.4)
            parent.addChild(rail)

            let strip = ModelEntity(mesh: deckStripMesh, materials: [mats.deckLightIce])
            strip.position = SIMD3<Float>(0, y * 0.78, 48.6)
            parent.addChild(strip)
        }

        // Extending armored docking-cage booms with port vermilion & starboard jade nav beacons.
        let boomMesh = MeshResource.generateBox(size: SIMD3<Float>(1.4, 1.4, 9.5), cornerRadius: 0.25)
        let navPodMesh = MeshResource.generateBox(size: SIMD3<Float>(1.65, 2.2, 1.65), cornerRadius: 0.22)
        for side in [-1.0 as Float, 1.0 as Float] {
            for y in [-4.5 as Float, 4.5 as Float] {
                let boom = ModelEntity(mesh: boomMesh, materials: [mats.trussCarbon])
                boom.position = SIMD3<Float>(side * 15.6, y, 52.8)
                parent.addChild(boom)
            }
            let navPod = ModelEntity(mesh: navPodMesh, materials: [side < 0 ? mats.portVermilion : mats.stbdJade])
            navPod.position = SIMD3<Float>(side * 16.4, 0.0, 52.5)
            parent.addChild(navPod)
        }

        let cautionPipMesh = MeshResource.generateBox(size: SIMD3<Float>(2.4, 0.95, 1.1), cornerRadius: 0.15)
        for y in [-7.1 as Float, 7.1 as Float] {
            let pip = ModelEntity(mesh: cautionPipMesh, materials: [mats.cautionAmber])
            pip.position = SIMD3<Float>(0, y, 49.8)
            parent.addChild(pip)
        }
    }

    private static func buildAftEngineeringAndRadiators(into parent: Entity, mats: StationMaterials) {
        let zAxisQuat = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))

        let reactorDrum = ModelEntity(mesh: MeshResource.generateCylinder(height: 44.0, radius: 19.5), materials: [mats.gunmetalHull])
        reactorDrum.position = SIMD3<Float>(0, 0, -68.0)
        reactorDrum.orientation = zAxisQuat
        parent.addChild(reactorDrum)

        let ringBandMesh = MeshResource.generateCylinder(height: 4.5, radius: 22.0)
        for zPos in [-54.0 as Float, -78.0 as Float] {
            let band = ModelEntity(mesh: ringBandMesh, materials: [mats.titaniumArmor])
            band.position = SIMD3<Float>(0, 0, zPos)
            band.orientation = zAxisQuat
            parent.addChild(band)
        }

        // 4 radial thermal radiator fins (90 deg apart) with dark carbon spine booms.
        let boomMesh = MeshResource.generateBox(size: SIMD3<Float>(2.2, 42.0, 3.0), cornerRadius: 0.35)
        let vaneMesh = MeshResource.generateBox(size: SIMD3<Float>(0.85, 36.0, 26.0), cornerRadius: 0.15)
        for i in 0..<4 {
            let rot = simd_quatf(angle: Float(i) * (.pi * 0.5) + .pi * 0.25, axis: SIMD3<Float>(0, 0, 1))
            let boom = ModelEntity(mesh: boomMesh, materials: [mats.trussCarbon])
            boom.position = rot.act(SIMD3<Float>(0, 39.0, -69.0))
            boom.orientation = rot
            parent.addChild(boom)

            let vane = ModelEntity(mesh: vaneMesh, materials: [mats.radiatorCopper])
            vane.position = rot.act(SIMD3<Float>(0, 41.0, -69.0))
            vane.orientation = rot
            parent.addChild(vane)
        }
    }

    private static func buildCommsSpireAndSensors(into parent: Entity, mats: StationMaterials) {
        let zAxisQuat = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))

        let lowerMast = ModelEntity(mesh: MeshResource.generateCylinder(height: 36.0, radius: 4.6), materials: [mats.titaniumArmor])
        lowerMast.position = SIMD3<Float>(0, 0, -108.0)
        lowerMast.orientation = zAxisQuat
        parent.addChild(lowerMast)

        let upperMast = ModelEntity(mesh: MeshResource.generateCylinder(height: 40.0, radius: 1.75), materials: [mats.trussCarbon])
        upperMast.position = SIMD3<Float>(0, 0, -142.0)
        upperMast.orientation = zAxisQuat
        parent.addChild(upperMast)

        let crossBarMesh = MeshResource.generateBox(size: SIMD3<Float>(34.0, 1.35, 1.65), cornerRadius: 0.25)
        let dishPodMesh = MeshResource.generateBox(size: SIMD3<Float>(4.2, 4.2, 2.0), cornerRadius: 0.4)
        for (idx, zPos) in [(-124.0 as Float), (-144.0 as Float)].enumerated() {
            let rot = simd_quatf(angle: Float(idx) * (.pi * 0.5), axis: SIMD3<Float>(0, 0, 1))
            let bar = ModelEntity(mesh: crossBarMesh, materials: [mats.titaniumArmor])
            bar.position = SIMD3<Float>(0, 0, zPos)
            bar.orientation = rot
            parent.addChild(bar)

            for tip in [-16.0 as Float, 16.0 as Float] {
                let pod = ModelEntity(mesh: dishPodMesh, materials: [mats.gunmetalHull])
                pod.position = rot.act(SIMD3<Float>(tip, 0, 0)) + SIMD3<Float>(0, 0, zPos)
                pod.orientation = rot
                parent.addChild(pod)
            }
        }

        let spireBeacon = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.35), materials: [mats.cautionAmber])
        spireBeacon.position = SIMD3<Float>(0, 0, -163.0)
        parent.addChild(spireBeacon)
    }

    private static func buildHabitatCentrifugeRing(into parent: Entity, mats: StationMaterials) {
        let ringRadius: Float = 155.0

        // 4 heavy twin-girder radial spokes with structural cross-bulkhead collars.
        let spokeLen: Float = ringRadius * 2.0 - 20.0
        let girderMesh = MeshResource.generateBox(size: SIMD3<Float>(3.6, spokeLen, 7.6), cornerRadius: 0.6)
        let crossRibMesh = MeshResource.generateBox(size: SIMD3<Float>(12.5, 4.2, 11.2), cornerRadius: 0.6)
        for s in 0..<2 {
            let rot = simd_quatf(angle: Float(s) * (.pi * 0.5), axis: SIMD3<Float>(0, 0, 1))
            for lateral in [-3.8 as Float, 3.8 as Float] {
                let girder = ModelEntity(mesh: girderMesh, materials: [mats.titaniumArmor])
                girder.position = rot.act(SIMD3<Float>(lateral, 0, 0))
                girder.orientation = rot
                parent.addChild(girder)
            }
            for dist in [-108.0 as Float, -68.0 as Float, 68.0 as Float, 108.0 as Float] {
                let rib = ModelEntity(mesh: crossRibMesh, materials: [mats.trussCarbon])
                rib.position = rot.act(SIMD3<Float>(0, dist, 0))
                rib.orientation = rot
                parent.addChild(rib)
            }
        }

        // 16 armored centrifuge habitat modules + expansion ribs + multi-deck lit window bands.
        let segmentCount = 16
        let chord = 2.0 * ringRadius * sin(.pi / Float(segmentCount)) * 1.05
        let segMesh = MeshResource.generateBox(size: SIMD3<Float>(chord, 22.0, 34.0), cornerRadius: 2.6)
        let jointRibMesh = MeshResource.generateBox(size: SIMD3<Float>(4.4, 24.6, 37.2), cornerRadius: 0.8)
        let spineArmorMesh = MeshResource.generateBox(size: SIMD3<Float>(chord * 0.72, 4.2, 22.0), cornerRadius: 0.7)
        let ochreTrimMesh = MeshResource.generateBox(size: SIMD3<Float>(chord * 0.84, 1.8, 35.4), cornerRadius: 0.3)
        let innerWinMesh = MeshResource.generateBox(size: SIMD3<Float>(chord * 0.76, 1.35, 3.6))
        let frontWinMesh = MeshResource.generateBox(size: SIMD3<Float>(chord * 0.64, 1.45, 0.8))

        for i in 0..<segmentCount {
            let theta = (Float(i) / Float(segmentCount)) * 2.0 * .pi
            let orient = simd_quatf(angle: theta + .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
            let cosT = cos(theta)
            let sinT = sin(theta)

            let seg = ModelEntity(mesh: segMesh, materials: [mats.titaniumArmor])
            seg.position = SIMD3<Float>(cosT * ringRadius, sinT * ringRadius, 0.0)
            seg.orientation = orient
            parent.addChild(seg)

            let jointTheta = theta + (.pi / Float(segmentCount))
            let joint = ModelEntity(mesh: jointRibMesh, materials: [mats.trussCarbon])
            joint.position = SIMD3<Float>(cos(jointTheta) * ringRadius, sin(jointTheta) * ringRadius, 0.0)
            joint.orientation = simd_quatf(angle: jointTheta + .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
            parent.addChild(joint)

            let innerR = ringRadius - 11.25
            let warmDeck = ModelEntity(mesh: innerWinMesh, materials: [mats.windowWarm])
            warmDeck.position = SIMD3<Float>(cosT * innerR, sinT * innerR, -5.8)
            warmDeck.orientation = orient
            parent.addChild(warmDeck)

            let coolDeck = ModelEntity(mesh: innerWinMesh, materials: [mats.windowCool])
            coolDeck.position = SIMD3<Float>(cosT * innerR, sinT * innerR, 5.8)
            coolDeck.orientation = orient
            parent.addChild(coolDeck)

            let frontWin = ModelEntity(mesh: frontWinMesh, materials: [i % 2 == 0 ? mats.windowWarm : mats.windowCool])
            frontWin.position = SIMD3<Float>(cosT * (ringRadius - 2.2), sinT * (ringRadius - 2.2), 17.15)
            frontWin.orientation = orient
            parent.addChild(frontWin)

            if i % 2 == 0 {
                let outerArmor = ModelEntity(mesh: spineArmorMesh, materials: [mats.gunmetalHull])
                outerArmor.position = SIMD3<Float>(cosT * (ringRadius + 11.4), sinT * (ringRadius + 11.4), 0.0)
                outerArmor.orientation = orient
                parent.addChild(outerArmor)

                let trim = ModelEntity(mesh: ochreTrimMesh, materials: [mats.hazardOchre])
                trim.position = SIMD3<Float>(cosT * (ringRadius + 4.8), sinT * (ringRadius + 4.8), 0.0)
                trim.orientation = orient
                parent.addChild(trim)
            }
        }
    }

    // MARK: - PBR Naval Titanium & Industrial Materials

    private static func makeStationMaterials() -> StationMaterials {
        let hullTex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating")

        var titaniumArmor = PhysicallyBasedMaterial()
        if let hullTex {
            titaniumArmor.baseColor = .init(tint: UIColor(red: 0.68, green: 0.73, blue: 0.80, alpha: 1.0), texture: .init(hullTex))
        } else {
            titaniumArmor.baseColor = .init(tint: UIColor(red: 0.28, green: 0.32, blue: 0.38, alpha: 1.0))
        }
        titaniumArmor.roughness = .init(floatLiteral: 0.34)
        titaniumArmor.metallic = .init(floatLiteral: 0.88)
        titaniumArmor.clearcoat = .init(floatLiteral: 0.12)
        titaniumArmor.clearcoatRoughness = .init(floatLiteral: 0.28)

        var gunmetalHull = PhysicallyBasedMaterial()
        if let hullTex {
            gunmetalHull.baseColor = .init(tint: UIColor(red: 0.32, green: 0.36, blue: 0.42, alpha: 1.0), texture: .init(hullTex))
        } else {
            gunmetalHull.baseColor = .init(tint: UIColor(red: 0.14, green: 0.16, blue: 0.20, alpha: 1.0))
        }
        gunmetalHull.roughness = .init(floatLiteral: 0.50)
        gunmetalHull.metallic = .init(floatLiteral: 0.86)

        var trussCarbon = PhysicallyBasedMaterial()
        trussCarbon.baseColor = .init(tint: UIColor(red: 0.10, green: 0.12, blue: 0.16, alpha: 1.0))
        trussCarbon.roughness = .init(floatLiteral: 0.62)
        trussCarbon.metallic = .init(floatLiteral: 0.80)

        var radiatorCopper = PhysicallyBasedMaterial()
        radiatorCopper.baseColor = .init(tint: UIColor(red: 0.18, green: 0.14, blue: 0.14, alpha: 1.0))
        radiatorCopper.roughness = .init(floatLiteral: 0.44)
        radiatorCopper.metallic = .init(floatLiteral: 0.78)
        radiatorCopper.emissiveColor = .init(color: UIColor(red: 0.72, green: 0.26, blue: 0.08, alpha: 1.0))
        radiatorCopper.emissiveIntensity = 0.24

        var hazardOchre = PhysicallyBasedMaterial()
        hazardOchre.baseColor = .init(tint: UIColor(red: 0.85, green: 0.64, blue: 0.29, alpha: 1.0))
        hazardOchre.roughness = .init(floatLiteral: 0.36)
        hazardOchre.metallic = .init(floatLiteral: 0.64)

        var dockField = UnlitMaterial(color: UIColor(red: 0.54, green: 0.74, blue: 0.88, alpha: 1.0))
        dockField.blending = .transparent(opacity: .init(floatLiteral: 0.36))

        return StationMaterials(
            titaniumArmor: titaniumArmor,
            gunmetalHull: gunmetalHull,
            trussCarbon: trussCarbon,
            radiatorCopper: radiatorCopper,
            hazardOchre: hazardOchre,
            windowWarm: UnlitMaterial(color: UIColor(red: 0.98, green: 0.86, blue: 0.64, alpha: 1.0)),
            windowCool: UnlitMaterial(color: UIColor(red: 0.82, green: 0.90, blue: 0.98, alpha: 1.0)),
            dockField: dockField,
            portVermilion: UnlitMaterial(color: UIColor(red: 0.88, green: 0.31, blue: 0.20, alpha: 1.0)),
            stbdJade: UnlitMaterial(color: UIColor(red: 0.37, green: 0.73, blue: 0.54, alpha: 1.0)),
            cautionAmber: UnlitMaterial(color: UIColor(red: 0.85, green: 0.64, blue: 0.29, alpha: 1.0)),
            deckLightIce: UnlitMaterial(color: UIColor(red: 0.92, green: 0.95, blue: 0.98, alpha: 1.0))
        )
    }
}
