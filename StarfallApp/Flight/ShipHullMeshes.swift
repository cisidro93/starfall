import Foundation
import RealityKit
import simd

/// Distinct multi-part hard-sci-fi 3D silhouettes for all 5 catalog Starfall ship hulls
/// (sf1v_kestrel, sf2a_viper, sf4c_cobra, sf7t_atlas, sf9x_astrolabe).
@MainActor
enum ShipHullMeshes {

    struct BuiltExterior {
        let root: Entity
        let leftPlume: ModelEntity
        let rightPlume: ModelEntity
    }

    static func buildExterior(hullID: String) -> BuiltExterior {
        let exterior = Entity()
        exterior.name = "ShipExterior"

        let style = HullMeshPrimitives.styleForHull(hullID)

        if let usdzInfo = usdzSpecForHull(hullID),
           let heroModel = StarfallAssetLoader.clone(named: usdzInfo.assetName) {
            exterior.addChild(heroModel)
            let (leftPlume, rightPlume) = HullMeshPrimitives.attachEnginePlumes(
                anchor: usdzInfo.engineAnchor, style: style, to: exterior
            )
            return BuiltExterior(root: exterior, leftPlume: leftPlume, rightPlume: rightPlume)
        }

        let mats = HullMeshPrimitives.makeMaterials(for: style)

        var armor = HullMeshAccumulator(name: "Armor_\(hullID)")
        var frame = HullMeshAccumulator(name: "Frame_\(hullID)")
        var trim = HullMeshAccumulator(name: "Trim_\(hullID)")
        var canopy = HullMeshAccumulator(name: "Canopy_\(hullID)")
        var glow = HullMeshAccumulator(name: "Glow_\(hullID)")

        let engineAnchor: SIMD3<Float>
        let beaconAnchor: SIMD3<Float>

        switch hullID {
        case "sf2a_viper":
            (engineAnchor, beaconAnchor) = buildViper(
                armor: &armor, frame: &frame, trim: &trim, canopy: &canopy, glow: &glow
            )
        case "sf4c_cobra":
            (engineAnchor, beaconAnchor) = buildCobra(
                armor: &armor, frame: &frame, trim: &trim, canopy: &canopy, glow: &glow
            )
        case "sf7t_atlas":
            (engineAnchor, beaconAnchor) = buildAtlas(
                armor: &armor, frame: &frame, trim: &trim, canopy: &canopy, glow: &glow
            )
        case "sf9x_astrolabe":
            (engineAnchor, beaconAnchor) = buildAstrolabe(
                armor: &armor, frame: &frame, trim: &trim, canopy: &canopy, glow: &glow
            )
        default:
            (engineAnchor, beaconAnchor) = buildKestrel(
                armor: &armor, frame: &frame, trim: &trim, canopy: &canopy, glow: &glow
            )
        }

        HullMeshPrimitives.attachMesh(armor, material: mats.armor, to: exterior)
        HullMeshPrimitives.attachMesh(frame, material: mats.frame, to: exterior)
        HullMeshPrimitives.attachMesh(trim, material: mats.trim, to: exterior)
        HullMeshPrimitives.attachMesh(canopy, material: mats.canopy, to: exterior)
        HullMeshPrimitives.attachMesh(glow, material: mats.glow, to: exterior)
        HullMeshPrimitives.attachNavBeacons(anchor: beaconAnchor, to: exterior)

        let (leftPlume, rightPlume) = HullMeshPrimitives.attachEnginePlumes(
            anchor: engineAnchor, style: style, to: exterior
        )

        return BuiltExterior(root: exterior, leftPlume: leftPlume, rightPlume: rightPlume)
    }

    private static func usdzSpecForHull(_ hullID: String) -> (assetName: String, engineAnchor: SIMD3<Float>)? {
        switch hullID {
        case "sf2a_viper":
            return ("ship_viper", SIMD3<Float>(0.74, 0.00, 3.04))
        case "sf4c_cobra":
            return ("ship_cobra", SIMD3<Float>(1.12, 0.00, 3.00))
        case "sf7t_atlas":
            return ("ship_atlas", SIMD3<Float>(1.48, -0.04, 3.46))
        case "sf9x_astrolabe":
            return ("ship_astrolabe", SIMD3<Float>(1.24, 0.02, 3.66))
        default:
            return ("ship_kestrel", SIMD3<Float>(0.86, -0.02, 2.86))
        }
    }

    // MARK: - 1. SF-1V Kestrel (Light Multi-Role Scout)

    private static func buildKestrel(
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        trim: inout HullMeshAccumulator,
        canopy: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) -> (engine: SIMD3<Float>, beacon: SIMD3<Float>) {
        // Sleek 8-sided faceted delta fuselage
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -4.20, y: -0.02, rx: 0.10, ryTop: 0.07, ryBot: 0.06, topFlat: 0.55),
            HullMeshPrimitives.octRing(z: -2.80, y: 0.00, rx: 0.58, ryTop: 0.28, ryBot: 0.22, topFlat: 0.55),
            HullMeshPrimitives.octRing(z: -1.10, y: 0.04, rx: 1.02, ryTop: 0.44, ryBot: 0.30, topFlat: 0.58),
            HullMeshPrimitives.octRing(z: 1.15, y: 0.05, rx: 1.38, ryTop: 0.46, ryBot: 0.32, topFlat: 0.62),
            HullMeshPrimitives.octRing(z: 2.55, y: 0.02, rx: 1.18, ryTop: 0.36, ryBot: 0.26, topFlat: 0.68),
        ])

        // Swept faceted delta wings with subtle anhedral droop
        armor.addMirroredLoft(rings: [
            HullMeshPrimitives.hexWingRing(x: 0.92, y: 0.02, zFront: -1.40, zBack: 2.30, thick: 0.24),
            HullMeshPrimitives.hexWingRing(x: 2.25, y: -0.04, zFront: 0.15, zBack: 2.15, thick: 0.15),
            HullMeshPrimitives.hexWingRing(x: 3.48, y: -0.11, zFront: 1.38, zBack: 2.02, thick: 0.08),
        ])

        // Ochre leading-edge tactical stripe & nose spine stripe
        trim.addMirroredLoft(rings: [
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(0.98, 0.06, -1.20), size: SIMD2<Float>(0.24, 0.07)),
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(3.35, -0.07, 1.46), size: SIMD2<Float>(0.18, 0.05)),
        ])
        trim.addBox(center: SIMD3<Float>(0.0, 0.48, -1.75), size: SIMD3<Float>(0.18, 0.04, 1.10))

        // Dorsal spine intake + recessed radiator slit
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -0.10, y: 0.48, rx: 0.34, ryTop: 0.18, ryBot: 0.06, topFlat: 0.50),
            HullMeshPrimitives.octRing(z: 0.60, y: 0.56, rx: 0.42, ryTop: 0.22, ryBot: 0.08, topFlat: 0.52),
            HullMeshPrimitives.octRing(z: 2.20, y: 0.44, rx: 0.32, ryTop: 0.16, ryBot: 0.06, topFlat: 0.54),
        ])
        frame.addBox(center: SIMD3<Float>(0.0, 0.54, -0.14), size: SIMD3<Float>(0.42, 0.18, 0.16))
        glow.addBox(center: SIMD3<Float>(0.0, 0.58, 1.35), size: SIMD3<Float>(0.18, 0.05, 0.72))

        // Ventral chin sensor pod
        frame.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.35, y: -0.34, rx: 0.18, ryTop: 0.10, ryBot: 0.12, topFlat: 0.60),
            HullMeshPrimitives.octRing(z: -1.35, y: -0.36, rx: 0.28, ryTop: 0.12, ryBot: 0.16, topFlat: 0.60),
            HullMeshPrimitives.octRing(z: -0.30, y: -0.30, rx: 0.22, ryTop: 0.10, ryBot: 0.12, topFlat: 0.60),
        ])
        glow.addBox(center: SIMD3<Float>(0.0, -0.36, -2.38), size: SIMD3<Float>(0.14, 0.08, 0.06))

        // Faceted armored fighter canopy + center bow frame
        canopy.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.10, y: 0.30, rx: 0.16, ryTop: 0.08, ryBot: 0.02, topFlat: 0.50),
            HullMeshPrimitives.octRing(z: -1.15, y: 0.44, rx: 0.48, ryTop: 0.22, ryBot: 0.04, topFlat: 0.48),
            HullMeshPrimitives.octRing(z: -0.05, y: 0.46, rx: 0.44, ryTop: 0.18, ryBot: 0.04, topFlat: 0.50),
        ])
        frame.addBox(center: SIMD3<Float>(0.0, 0.63, -0.60), size: SIMD3<Float>(0.07, 0.05, 1.35))

        // Canted twin tail stabilizers
        let finRotL = simd_quatf(angle: 0.30, axis: SIMD3<Float>(0, 0, 1))
        let finRotR = simd_quatf(angle: -0.30, axis: SIMD3<Float>(0, 0, 1))
        armor.addBox(center: SIMD3<Float>(-1.35, 0.48, 1.88), size: SIMD3<Float>(0.10, 0.86, 1.38), rotation: finRotL)
        armor.addBox(center: SIMD3<Float>(1.35, 0.48, 1.88), size: SIMD3<Float>(0.10, 0.86, 1.38), rotation: finRotR)
        trim.addBox(center: SIMD3<Float>(-1.46, 0.78, 1.98), size: SIMD3<Float>(0.11, 0.16, 0.92), rotation: finRotL)
        trim.addBox(center: SIMD3<Float>(1.46, 0.78, 1.98), size: SIMD3<Float>(0.11, 0.16, 0.92), rotation: finRotR)

        HullMeshPrimitives.addTwinEngineBells(
            x: 0.86, y: -0.02, zStart: 1.40, zBellEnd: 2.86,
            shroudRadius: 0.46, bellRadius: 0.38, armor: &armor, frame: &frame, glow: &glow
        )
        return (SIMD3<Float>(0.86, -0.02, 2.86), SIMD3<Float>(3.52, -0.11, 1.72))
    }

    // MARK: - 2. SF-2A Viper (Heavy Combat Interceptor)

    private static func buildViper(
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        trim: inout HullMeshAccumulator,
        canopy: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) -> (engine: SIMD3<Float>, beacon: SIMD3<Float>) {
        // Aggressive long needle-nose interceptor fuselage
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -4.85, y: -0.03, rx: 0.08, ryTop: 0.05, ryBot: 0.05, topFlat: 0.50),
            HullMeshPrimitives.octRing(z: -3.10, y: -0.01, rx: 0.46, ryTop: 0.24, ryBot: 0.18, topFlat: 0.50),
            HullMeshPrimitives.octRing(z: -1.10, y: 0.04, rx: 0.88, ryTop: 0.38, ryBot: 0.26, topFlat: 0.54),
            HullMeshPrimitives.octRing(z: 1.40, y: 0.05, rx: 1.16, ryTop: 0.42, ryBot: 0.28, topFlat: 0.58),
            HullMeshPrimitives.octRing(z: 2.75, y: 0.02, rx: 1.05, ryTop: 0.34, ryBot: 0.24, topFlat: 0.64),
        ])

        // Forward-swept combat strakes + cropped aft stabilizers
        armor.addMirroredLoft(rings: [
            HullMeshPrimitives.hexWingRing(x: 0.84, y: -0.02, zFront: -0.55, zBack: 2.15, thick: 0.22),
            HullMeshPrimitives.hexWingRing(x: 2.05, y: -0.03, zFront: -1.05, zBack: 0.85, thick: 0.14),
            HullMeshPrimitives.hexWingRing(x: 3.12, y: -0.05, zFront: -1.65, zBack: -0.45, thick: 0.08),
        ])
        armor.addMirroredLoft(rings: [
            HullMeshPrimitives.hexWingRing(x: 0.96, y: 0.04, zFront: 1.45, zBack: 2.68, thick: 0.18),
            HullMeshPrimitives.hexWingRing(x: 2.10, y: 0.14, zFront: 2.05, zBack: 2.75, thick: 0.09),
        ])

        // Vermilion combat stripes on forward-swept strakes & nose
        trim.addMirroredLoft(rings: [
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(2.96, 0.00, -1.48), size: SIMD2<Float>(0.16, 0.05)),
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(0.90, 0.04, -0.42), size: SIMD2<Float>(0.22, 0.06)),
        ])
        trim.addBox(center: SIMD3<Float>(0.0, 0.24, -3.20), size: SIMD3<Float>(0.20, 0.04, 1.65))

        // Twin over-wing kinetic / rail pods with gunmetal twin barrels
        for side: Float in [-1.0, 1.0] {
            let px = side * 1.38
            armor.addLoft(rings: [
                HullMeshPrimitives.octRing(z: -1.45, y: 0.30, rx: 0.22, ryTop: 0.14, ryBot: 0.14, topFlat: 0.60, xOffset: px),
                HullMeshPrimitives.octRing(z: -0.10, y: 0.32, rx: 0.30, ryTop: 0.18, ryBot: 0.16, topFlat: 0.60, xOffset: px),
                HullMeshPrimitives.octRing(z: 1.35, y: 0.28, rx: 0.24, ryTop: 0.14, ryBot: 0.14, topFlat: 0.60, xOffset: px),
            ])
            frame.addTube(
                from: SIMD3<Float>(px - side * 0.08, 0.30, -1.35),
                to: SIMD3<Float>(px - side * 0.08, 0.30, -2.55), rStart: 0.065, rEnd: 0.05, sides: 8
            )
            frame.addTube(
                from: SIMD3<Float>(px + side * 0.08, 0.30, -1.35),
                to: SIMD3<Float>(px + side * 0.08, 0.30, -2.40), rStart: 0.065, rEnd: 0.05, sides: 8
            )
            trim.addBox(center: SIMD3<Float>(px, 0.47, -0.15), size: SIMD3<Float>(0.16, 0.04, 1.15))
        }

        // Low-slung armored interceptor canopy + dorsal spine ridge
        canopy.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.25, y: 0.26, rx: 0.14, ryTop: 0.07, ryBot: 0.02, topFlat: 0.50),
            HullMeshPrimitives.octRing(z: -1.20, y: 0.40, rx: 0.42, ryTop: 0.20, ryBot: 0.04, topFlat: 0.46),
            HullMeshPrimitives.octRing(z: 0.10, y: 0.42, rx: 0.38, ryTop: 0.16, ryBot: 0.04, topFlat: 0.50),
        ])
        armor.addBox(center: SIMD3<Float>(0.0, 0.46, 1.35), size: SIMD3<Float>(0.24, 0.22, 2.15))
        glow.addBox(center: SIMD3<Float>(0.0, 0.56, 1.55), size: SIMD3<Float>(0.10, 0.04, 0.85))

        HullMeshPrimitives.addTwinEngineBells(
            x: 0.74, y: 0.00, zStart: 1.55, zBellEnd: 3.04,
            shroudRadius: 0.44, bellRadius: 0.36, armor: &armor, frame: &frame, glow: &glow
        )
        return (SIMD3<Float>(0.74, 0.00, 3.04), SIMD3<Float>(3.14, -0.05, -1.10))
    }

    // MARK: - 3. SF-4C Cobra (Multi-Role Cruiser)

    private static func buildCobra(
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        trim: inout HullMeshAccumulator,
        canopy: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) -> (engine: SIMD3<Float>, beacon: SIMD3<Float>) {
        // Broad faceted stealth-wedge hull
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -3.85, y: -0.02, rx: 0.56, ryTop: 0.14, ryBot: 0.12, topFlat: 0.72),
            HullMeshPrimitives.octRing(z: -2.10, y: 0.02, rx: 1.85, ryTop: 0.38, ryBot: 0.30, topFlat: 0.74),
            HullMeshPrimitives.octRing(z: 0.35, y: 0.06, rx: 3.10, ryTop: 0.56, ryBot: 0.42, topFlat: 0.76),
            HullMeshPrimitives.octRing(z: 2.35, y: 0.04, rx: 2.65, ryTop: 0.48, ryBot: 0.38, topFlat: 0.78),
            HullMeshPrimitives.octRing(z: 2.85, y: 0.02, rx: 1.95, ryTop: 0.38, ryBot: 0.30, topFlat: 0.80),
        ])

        // Outer beveled stealth wingtips
        armor.addMirroredLoft(rings: [
            HullMeshPrimitives.hexWingRing(x: 2.75, y: 0.02, zFront: -0.40, zBack: 2.25, thick: 0.36),
            HullMeshPrimitives.hexWingRing(x: 3.96, y: -0.04, zFront: 0.95, zBack: 2.05, thick: 0.14),
        ])

        // Twin armored cargo sponsons with structural rib bands
        for side: Float in [-1.0, 1.0] {
            let sx = side * 2.25
            armor.addLoft(rings: [
                HullMeshPrimitives.octRing(z: -1.55, y: -0.06, rx: 0.52, ryTop: 0.28, ryBot: 0.30, topFlat: 0.68, xOffset: sx),
                HullMeshPrimitives.octRing(z: 0.35, y: -0.06, rx: 0.62, ryTop: 0.34, ryBot: 0.34, topFlat: 0.70, xOffset: sx),
                HullMeshPrimitives.octRing(z: 2.15, y: -0.06, rx: 0.52, ryTop: 0.28, ryBot: 0.30, topFlat: 0.68, xOffset: sx),
            ])
            for zRib: Float in [-0.70, 0.35, 1.40] {
                frame.addBox(center: SIMD3<Float>(sx, -0.06, zRib), size: SIMD3<Float>(1.28, 0.70, 0.12))
            }
            trim.addBox(center: SIMD3<Float>(sx, 0.30, 0.30), size: SIMD3<Float>(0.55, 0.05, 2.80))
        }

        // Dorsal utility turret housing + twin barrels
        frame.addTube(
            from: SIMD3<Float>(0.0, 0.54, 0.65), to: SIMD3<Float>(0.0, 0.74, 0.65),
            rStart: 0.52, rEnd: 0.42, sides: 10
        )
        armor.addBox(center: SIMD3<Float>(0.0, 0.78, 0.72), size: SIMD3<Float>(0.68, 0.24, 0.86))
        frame.addTube(from: SIMD3<Float>(-0.18, 0.78, 0.30), to: SIMD3<Float>(-0.18, 0.78, -0.45), rStart: 0.055, rEnd: 0.045, sides: 8)
        frame.addTube(from: SIMD3<Float>(0.18, 0.78, 0.30), to: SIMD3<Float>(0.18, 0.78, -0.45), rStart: 0.055, rEnd: 0.045, sides: 8)

        // Wide recessed cruiser canopy + machined steel-blue prow trim
        canopy.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.75, y: 0.34, rx: 0.55, ryTop: 0.14, ryBot: 0.02, topFlat: 0.72),
            HullMeshPrimitives.octRing(z: -1.45, y: 0.52, rx: 0.86, ryTop: 0.20, ryBot: 0.04, topFlat: 0.70),
            HullMeshPrimitives.octRing(z: -0.45, y: 0.54, rx: 0.82, ryTop: 0.16, ryBot: 0.04, topFlat: 0.72),
        ])
        trim.addBox(center: SIMD3<Float>(0.0, 0.18, -3.55), size: SIMD3<Float>(0.92, 0.06, 0.36))
        glow.addBox(center: SIMD3<Float>(0.0, 0.56, 1.95), size: SIMD3<Float>(0.65, 0.05, 0.14))

        HullMeshPrimitives.addTwinEngineBells(
            x: 1.12, y: 0.00, zStart: 1.85, zBellEnd: 3.00,
            shroudRadius: 0.54, bellRadius: 0.45, armor: &armor, frame: &frame, glow: &glow
        )
        return (SIMD3<Float>(1.12, 0.00, 3.00), SIMD3<Float>(4.00, -0.04, 1.55))
    }

    // MARK: - 4. SF-7T Atlas (Industrial Miner & Heavy Freighter)

    private static func buildAtlas(
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        trim: inout HullMeshAccumulator,
        canopy: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) -> (engine: SIMD3<Float>, beacon: SIMD3<Float>) {
        // Rugged industrial central spine + exposed cross-truss girders
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.40, y: 0.05, rx: 0.96, ryTop: 0.58, ryBot: 0.50, topFlat: 0.74),
            HullMeshPrimitives.octRing(z: 0.20, y: 0.05, rx: 1.12, ryTop: 0.66, ryBot: 0.56, topFlat: 0.76),
            HullMeshPrimitives.octRing(z: 2.85, y: 0.05, rx: 1.24, ryTop: 0.68, ryBot: 0.58, topFlat: 0.76),
        ])
        for zBeam: Float in [-1.40, -0.15, 1.10, 2.25] {
            frame.addBox(center: SIMD3<Float>(0.0, 0.08, zBeam), size: SIMD3<Float>(4.75, 0.22, 0.24))
            frame.addBox(center: SIMD3<Float>(0.0, -0.26, zBeam), size: SIMD3<Float>(4.50, 0.16, 0.20))
        }

        // Twin forward mining / tractor prongs with industrial ochre hazard bumpers
        for side: Float in [-1.0, 1.0] {
            let px = side * 1.38
            armor.addLoft(rings: [
                HullMeshPrimitives.octRing(z: -4.60, y: -0.08, rx: 0.28, ryTop: 0.26, ryBot: 0.26, topFlat: 0.68, xOffset: px),
                HullMeshPrimitives.octRing(z: -3.20, y: -0.05, rx: 0.42, ryTop: 0.34, ryBot: 0.34, topFlat: 0.70, xOffset: px),
                HullMeshPrimitives.octRing(z: -1.80, y: 0.02, rx: 0.54, ryTop: 0.44, ryBot: 0.42, topFlat: 0.72, xOffset: px),
            ])
            frame.addBox(center: SIMD3<Float>(px - side * 0.32, -0.06, -3.55), size: SIMD3<Float>(0.14, 0.22, 2.05))
            glow.addBox(center: SIMD3<Float>(px - side * 0.39, -0.06, -3.65), size: SIMD3<Float>(0.04, 0.10, 1.65))
            trim.addBox(center: SIMD3<Float>(px, 0.24, -4.15), size: SIMD3<Float>(0.58, 0.12, 0.65))
            trim.addBox(center: SIMD3<Float>(px, -0.34, -4.15), size: SIMD3<Float>(0.58, 0.12, 0.65))
        }
        frame.addBox(center: SIMD3<Float>(0.0, -0.28, -2.85), size: SIMD3<Float>(2.50, 0.16, 0.26))

        // Four modular octagonal side ore pods with ochre hazard collars & fender rails
        for side: Float in [-1.0, 1.0] {
            let ox = side * 2.42
            for zPod: Float in [-0.72, 1.12] {
                armor.addTube(
                    from: SIMD3<Float>(ox, 0.02, zPod - 0.72), to: SIMD3<Float>(ox, 0.02, zPod + 0.72),
                    rStart: 0.62, rEnd: 0.62, sides: 8
                )
                trim.addTube(
                    from: SIMD3<Float>(ox, 0.02, zPod - 0.16), to: SIMD3<Float>(ox, 0.02, zPod + 0.16),
                    rStart: 0.65, rEnd: 0.65, sides: 8
                )
                frame.addBox(center: SIMD3<Float>(ox, 0.02, zPod - 0.74), size: SIMD3<Float>(1.10, 1.10, 0.10))
                frame.addBox(center: SIMD3<Float>(ox, 0.02, zPod + 0.74), size: SIMD3<Float>(1.10, 1.10, 0.10))
            }
            frame.addBox(center: SIMD3<Float>(side * 3.06, 0.02, 0.20), size: SIMD3<Float>(0.12, 0.24, 3.65))
        }

        // Raised armored industrial bridge cab
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -2.05, y: 0.78, rx: 0.76, ryTop: 0.34, ryBot: 0.22, topFlat: 0.78),
            HullMeshPrimitives.octRing(z: -0.35, y: 0.84, rx: 0.86, ryTop: 0.38, ryBot: 0.24, topFlat: 0.80),
        ])
        canopy.addBox(center: SIMD3<Float>(0.0, 0.86, -2.06), size: SIMD3<Float>(1.26, 0.34, 0.14))
        trim.addBox(center: SIMD3<Float>(0.0, 1.21, -1.20), size: SIMD3<Float>(1.30, 0.06, 0.44))

        HullMeshPrimitives.addTwinEngineBells(
            x: 1.48, y: -0.04, zStart: 2.05, zBellEnd: 3.46,
            shroudRadius: 0.66, bellRadius: 0.54, armor: &armor, frame: &frame, glow: &glow
        )
        return (SIMD3<Float>(1.48, -0.04, 3.46), SIMD3<Float>(3.14, 0.14, 0.20))
    }

    // MARK: - 5. SF-9X Astrolabe (Command Corvette)

    private static func buildAstrolabe(
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        trim: inout HullMeshAccumulator,
        canopy: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) -> (engine: SIMD3<Float>, beacon: SIMD3<Float>) {
        // Multi-deck naval warship hull with sloped battleship prow
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -5.20, y: -0.02, rx: 0.38, ryTop: 0.16, ryBot: 0.14, topFlat: 0.70),
            HullMeshPrimitives.octRing(z: -3.20, y: 0.02, rx: 1.24, ryTop: 0.44, ryBot: 0.38, topFlat: 0.72),
            HullMeshPrimitives.octRing(z: -0.60, y: 0.06, rx: 1.88, ryTop: 0.62, ryBot: 0.52, topFlat: 0.74),
            HullMeshPrimitives.octRing(z: 2.15, y: 0.06, rx: 2.05, ryTop: 0.66, ryBot: 0.54, topFlat: 0.76),
            HullMeshPrimitives.octRing(z: 3.30, y: 0.04, rx: 1.78, ryTop: 0.56, ryBot: 0.46, topFlat: 0.78),
        ])

        // Swept armored flank decks & naval winglets
        armor.addMirroredLoft(rings: [
            HullMeshPrimitives.hexWingRing(x: 1.75, y: 0.04, zFront: -1.45, zBack: 2.75, thick: 0.44),
            HullMeshPrimitives.hexWingRing(x: 2.75, y: 0.05, zFront: 0.10, zBack: 2.60, thick: 0.26),
            HullMeshPrimitives.hexWingRing(x: 3.40, y: 0.08, zFront: 1.10, zBack: 2.35, thick: 0.14),
        ])

        // Twin forward railgun channels flanking the prow
        for side: Float in [-1.0, 1.0] {
            let rx = side * 0.76
            frame.addBox(center: SIMD3<Float>(rx, 0.24, -3.15), size: SIMD3<Float>(0.26, 0.18, 3.55))
            armor.addBox(center: SIMD3<Float>(rx + side * 0.14, 0.24, -3.10), size: SIMD3<Float>(0.10, 0.24, 3.60))
            glow.addBox(center: SIMD3<Float>(rx, 0.34, -3.20), size: SIMD3<Float>(0.08, 0.03, 3.10))
            trim.addBox(center: SIMD3<Float>(side * 1.92, 0.36, 0.65), size: SIMD3<Float>(0.16, 0.06, 3.15))
        }

        // Recessed multi-deck dorsal bridge citadel + command mast
        armor.addLoft(rings: [
            HullMeshPrimitives.octRing(z: -0.65, y: 0.76, rx: 0.88, ryTop: 0.30, ryBot: 0.14, topFlat: 0.74),
            HullMeshPrimitives.octRing(z: 0.55, y: 0.92, rx: 0.96, ryTop: 0.36, ryBot: 0.18, topFlat: 0.76),
            HullMeshPrimitives.octRing(z: 2.05, y: 0.86, rx: 0.82, ryTop: 0.30, ryBot: 0.16, topFlat: 0.78),
        ])
        canopy.addBox(center: SIMD3<Float>(0.0, 0.96, -0.45), size: SIMD3<Float>(1.38, 0.22, 0.42))
        trim.addBox(center: SIMD3<Float>(0.0, 1.24, 0.65), size: SIMD3<Float>(0.64, 0.06, 1.65))
        frame.addBox(center: SIMD3<Float>(0.0, 1.48, 1.15), size: SIMD3<Float>(0.09, 0.52, 0.82))
        glow.addBox(center: SIMD3<Float>(0.0, 1.74, 1.25), size: SIMD3<Float>(0.08, 0.06, 0.18))

        // Prominent ventral naval keel fin
        armor.addLoft(rings: [
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(0.0, -0.62, -1.15), size: SIMD2<Float>(0.22, 0.28)),
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(0.0, -0.94, 0.75), size: SIMD2<Float>(0.16, 0.62)),
            HullMeshPrimitives.boxRing(center: SIMD3<Float>(0.0, -0.84, 2.55), size: SIMD2<Float>(0.14, 0.48)),
        ])
        trim.addBox(center: SIMD3<Float>(0.0, -1.24, 1.10), size: SIMD3<Float>(0.16, 0.06, 2.20))

        // Armored naval engine block & twin bells
        HullMeshPrimitives.addTwinEngineBells(
            x: 1.24, y: 0.02, zStart: 2.05, zBellEnd: 3.66,
            shroudRadius: 0.64, bellRadius: 0.52, armor: &armor, frame: &frame, glow: &glow
        )
        return (SIMD3<Float>(1.24, 0.02, 3.66), SIMD3<Float>(3.44, 0.08, 1.75))
    }
}
