import Foundation
import RealityKit
import UIKit
import simd

/// Builds per-hull Naval Titanium & Ice-White armored cockpit interiors with
/// multi-angle canopy struts, corner reinforcement gussets, angled glare-shield
/// MFD coaming below the sightline, palette micro-status bars, and subtle bounce light.
@MainActor
enum CockpitInteriorBuilder {

    private struct CockpitProfile {
        let lowerSpreadX: Float
        let upperSpreadX: Float
        let topY: Float
        let frontZ: Float
        let topZ: Float
        let strutWidth: Float
        let strutDepth: Float
        let hasTwinStruts: Bool
        let hasIndustrialBraces: Bool
        let accentColor: UIColor
        let secondaryAccentColor: UIColor
    }

    static func makeCockpitInterior(hullID: String) -> Entity {
        let interior = Entity()
        interior.name = "CockpitInteriorFrame"

        if let canopyModel = StarfallAssetLoader.clone(named: "cockpit_canopy") {
            interior.addChild(canopyModel)
            attachBounceLight(to: interior)
            return interior
        }

        let profile = profileForHull(hullID)
        let mats = makeCockpitMaterials(profile: profile)

        var struts = HullMeshAccumulator(name: "CockpitStruts_\(hullID)")
        var gussets = HullMeshAccumulator(name: "CockpitGussets_\(hullID)")
        var coaming = HullMeshAccumulator(name: "CockpitCoaming_\(hullID)")
        var bezels = HullMeshAccumulator(name: "CockpitBezels_\(hullID)")
        var iceTrim = HullMeshAccumulator(name: "CockpitIceIndicators_\(hullID)")
        var steelTrim = HullMeshAccumulator(name: "CockpitSteelIndicators_\(hullID)")
        var accentTrim = HullMeshAccumulator(name: "CockpitAccentIndicators_\(hullID)")
        var jadeTrim = HullMeshAccumulator(name: "CockpitNominalIndicators_\(hullID)")

        buildCanopyFrame(profile: profile, struts: &struts, gussets: &gussets)
        buildOverheadBrow(
            profile: profile,
            struts: &struts,
            bezels: &bezels,
            iceTrim: &iceTrim,
            steelTrim: &steelTrim,
            accentTrim: &accentTrim
        )
        buildGlareShieldAndMFDs(
            profile: profile,
            coaming: &coaming,
            bezels: &bezels,
            iceTrim: &iceTrim,
            steelTrim: &steelTrim,
            accentTrim: &accentTrim,
            jadeTrim: &jadeTrim
        )

        HullMeshPrimitives.attachMesh(struts, material: mats.strut, to: interior)
        HullMeshPrimitives.attachMesh(gussets, material: mats.gusset, to: interior)
        HullMeshPrimitives.attachMesh(coaming, material: mats.coaming, to: interior)
        HullMeshPrimitives.attachMesh(bezels, material: mats.bezel, to: interior)
        HullMeshPrimitives.attachMesh(iceTrim, material: mats.iceWhite, to: interior)
        HullMeshPrimitives.attachMesh(steelTrim, material: mats.steelBlue, to: interior)
        HullMeshPrimitives.attachMesh(accentTrim, material: mats.accent, to: interior)
        HullMeshPrimitives.attachMesh(jadeTrim, material: mats.jade, to: interior)

        attachBounceLight(to: interior)
        return interior
    }

    // MARK: - Per-Hull Cockpit Framing Profiles

    private static func profileForHull(_ hullID: String) -> CockpitProfile {
        let steelBlue = UIColor(red: 0.49, green: 0.61, blue: 0.71, alpha: 1.0)
        let ochre = UIColor(red: 0.85, green: 0.64, blue: 0.29, alpha: 1.0)
        let vermilion = UIColor(red: 0.88, green: 0.31, blue: 0.20, alpha: 1.0)
        let commandGold = UIColor(red: 0.86, green: 0.69, blue: 0.34, alpha: 1.0)

        switch hullID {
        case "sf2a_viper":
            return CockpitProfile(
                lowerSpreadX: 0.65, upperSpreadX: 0.53, topY: 0.43, frontZ: -1.08, topZ: -0.84,
                strutWidth: 0.036, strutDepth: 0.052,
                hasTwinStruts: false, hasIndustrialBraces: false,
                accentColor: vermilion, secondaryAccentColor: steelBlue
            )
        case "sf4c_cobra":
            return CockpitProfile(
                lowerSpreadX: 0.80, upperSpreadX: 0.67, topY: 0.47, frontZ: -1.10, topZ: -0.86,
                strutWidth: 0.042, strutDepth: 0.058,
                hasTwinStruts: true, hasIndustrialBraces: false,
                accentColor: steelBlue, secondaryAccentColor: ochre
            )
        case "sf7t_atlas":
            return CockpitProfile(
                lowerSpreadX: 0.86, upperSpreadX: 0.75, topY: 0.49, frontZ: -1.12, topZ: -0.88,
                strutWidth: 0.052, strutDepth: 0.068,
                hasTwinStruts: false, hasIndustrialBraces: true,
                accentColor: ochre, secondaryAccentColor: steelBlue
            )
        case "sf9x_astrolabe":
            return CockpitProfile(
                lowerSpreadX: 0.82, upperSpreadX: 0.69, topY: 0.48, frontZ: -1.10, topZ: -0.86,
                strutWidth: 0.044, strutDepth: 0.060,
                hasTwinStruts: true, hasIndustrialBraces: false,
                accentColor: commandGold, secondaryAccentColor: steelBlue
            )
        default:
            return CockpitProfile(
                lowerSpreadX: 0.68, upperSpreadX: 0.56, topY: 0.45, frontZ: -1.08, topZ: -0.85,
                strutWidth: 0.038, strutDepth: 0.054,
                hasTwinStruts: false, hasIndustrialBraces: false,
                accentColor: ochre, secondaryAccentColor: steelBlue
            )
        }
    }

    // MARK: - Materials

    private struct CockpitMaterials {
        let strut: PhysicallyBasedMaterial
        let gusset: PhysicallyBasedMaterial
        let coaming: PhysicallyBasedMaterial
        let bezel: PhysicallyBasedMaterial
        let iceWhite: UnlitMaterial
        let steelBlue: UnlitMaterial
        let accent: UnlitMaterial
        let jade: UnlitMaterial
    }

    private static func makeCockpitMaterials(profile: CockpitProfile) -> CockpitMaterials {
        var strut = PhysicallyBasedMaterial()
        strut.baseColor = .init(tint: UIColor(red: 0.11, green: 0.13, blue: 0.17, alpha: 1.0))
        strut.metallic = .init(floatLiteral: 0.86)
        strut.roughness = .init(floatLiteral: 0.36)

        var gusset = PhysicallyBasedMaterial()
        gusset.baseColor = .init(tint: UIColor(red: 0.07, green: 0.09, blue: 0.12, alpha: 1.0))
        gusset.metallic = .init(floatLiteral: 0.90)
        gusset.roughness = .init(floatLiteral: 0.46)

        var coaming = PhysicallyBasedMaterial()
        coaming.baseColor = .init(tint: UIColor(red: 0.05, green: 0.06, blue: 0.08, alpha: 1.0))
        coaming.metallic = .init(floatLiteral: 0.16)
        coaming.roughness = .init(floatLiteral: 0.84)

        var bezel = PhysicallyBasedMaterial()
        bezel.baseColor = .init(tint: UIColor(red: 0.09, green: 0.11, blue: 0.14, alpha: 1.0))
        bezel.metallic = .init(floatLiteral: 0.72)
        bezel.roughness = .init(floatLiteral: 0.42)

        let iceWhite = UnlitMaterial(color: UIColor(red: 0.92, green: 0.95, blue: 0.96, alpha: 1.0))
        let steelBlue = UnlitMaterial(color: profile.secondaryAccentColor)
        let accent = UnlitMaterial(color: profile.accentColor)
        let jade = UnlitMaterial(color: UIColor(red: 0.37, green: 0.73, blue: 0.54, alpha: 1.0))

        return CockpitMaterials(
            strut: strut, gusset: gusset, coaming: coaming, bezel: bezel,
            iceWhite: iceWhite, steelBlue: steelBlue, accent: accent, jade: jade
        )
    }

    // MARK: - Armored Canopy Frame Struts & Corner Gussets

    private static func buildCanopyFrame(
        profile: CockpitProfile,
        struts: inout HullMeshAccumulator,
        gussets: inout HullMeshAccumulator
    ) {
        let lowerY: Float = -0.35
        let rearZ: Float = -0.18
        let rearX = profile.lowerSpreadX + 0.14
        let sw = profile.strutWidth
        let sd = profile.strutDepth

        for side: Float in [-1.0, 1.0] {
            let botFront = SIMD3<Float>(side * profile.lowerSpreadX, lowerY, profile.frontZ)
            let topFront = SIMD3<Float>(side * profile.upperSpreadX, profile.topY, profile.topZ)
            let botRear = SIMD3<Float>(side * rearX, lowerY + 0.04, rearZ)
            let topRear = SIMD3<Float>(side * (profile.upperSpreadX + 0.16), profile.topY + 0.07, rearZ)

            // Primary raked forward A-pillar
            struts.addStrut(from: botFront, to: topFront, width: sw, depth: sd)
            // Lower side canopy sill & upper side canopy rail (wraps free-look periphery)
            struts.addStrut(from: botFront, to: botRear, width: sw * 1.15, depth: sd * 1.05)
            struts.addStrut(from: topFront, to: topRear, width: sw * 0.95, depth: sd * 0.95)
            // Aft B-pillar closing side viewport frame
            struts.addStrut(from: botRear, to: topRear, width: sw * 1.10, depth: sd * 1.10)

            // Chamfered corner reinforcement gussets at top & bottom windshield corners
            let topGussetA = topFront + SIMD3<Float>(-side * 0.12, 0.0, 0.0)
            let topGussetB = lerp(topFront, botFront, 0.16)
            gussets.addStrut(from: topGussetA, to: topGussetB, width: sw * 0.72, depth: sd * 0.85)

            let botGussetA = botFront + SIMD3<Float>(-side * 0.13, 0.01, -0.02)
            let botGussetB = lerp(botFront, topFront, 0.15)
            gussets.addStrut(from: botGussetA, to: botGussetB, width: sw * 0.78, depth: sd * 0.90)

            // Cruiser & Corvette secondary parallel twin-strut framing
            if profile.hasTwinStruts {
                let outerBot = botFront + SIMD3<Float>(side * 0.10, 0.01, 0.09)
                let outerTop = topFront + SIMD3<Float>(side * 0.11, 0.01, 0.09)
                struts.addStrut(from: outerBot, to: outerTop, width: sw * 0.72, depth: sd * 0.75)
                gussets.addStrut(
                    from: lerp(botFront, topFront, 0.52),
                    to: lerp(outerBot, outerTop, 0.52),
                    width: sw * 0.65, depth: sd * 0.72
                )
            }

            // Atlas industrial cage cross-bracing (kept well outside central sightline)
            if profile.hasIndustrialBraces {
                let braceTop = topFront + SIMD3<Float>(-side * 0.20, 0.0, 0.0)
                let braceMid = lerp(topFront, botFront, 0.28)
                gussets.addStrut(from: braceTop, to: braceMid, width: sw * 0.85, depth: sd * 0.88)
                let sillStub = botFront + SIMD3<Float>(side * 0.06, 0.02, 0.22)
                gussets.addStrut(
                    from: sillStub,
                    to: lerp(botFront, topFront, 0.34),
                    width: sw * 0.75, depth: sd * 0.82
                )
            }
        }
    }

    // MARK: - Angled Overhead Instrument Brow

    private static func buildOverheadBrow(
        profile: CockpitProfile,
        struts: inout HullMeshAccumulator,
        bezels: inout HullMeshAccumulator,
        iceTrim: inout HullMeshAccumulator,
        steelTrim: inout HullMeshAccumulator,
        accentTrim: inout HullMeshAccumulator
    ) {
        let leftCorner = SIMD3<Float>(-profile.upperSpreadX, profile.topY, profile.topZ)
        let rightCorner = SIMD3<Float>(profile.upperSpreadX, profile.topY, profile.topZ)
        let browSpan = profile.upperSpreadX * 2.0

        // Main armored overhead header beam
        struts.addStrut(
            from: leftCorner, to: rightCorner,
            width: profile.strutWidth * 1.15, depth: profile.strutDepth * 1.20
        )

        // Angled overhead instrument visor hood tilted slightly toward the pilot
        let visorRot = simd_quatf(angle: 0.28, axis: SIMD3<Float>(1, 0, 0))
        bezels.addBox(
            center: SIMD3<Float>(0.0, profile.topY + 0.032, profile.topZ + 0.055),
            size: SIMD3<Float>(browSpan * 0.86, 0.032, 0.14),
            rotation: visorRot
        )

        // Subtle overhead micro-annunciator hairlines (Ice-White + Steel-Blue + Hull Accent)
        let barY = profile.topY - 0.010
        let barZ = profile.topZ + 0.024
        steelTrim.addBox(center: SIMD3<Float>(-0.22, barY, barZ), size: SIMD3<Float>(0.16, 0.005, 0.008))
        steelTrim.addBox(center: SIMD3<Float>(0.22, barY, barZ), size: SIMD3<Float>(0.16, 0.005, 0.008))
        iceTrim.addBox(center: SIMD3<Float>(0.0, barY, barZ), size: SIMD3<Float>(0.12, 0.005, 0.008))
        accentTrim.addBox(center: SIMD3<Float>(-0.085, barY, barZ), size: SIMD3<Float>(0.018, 0.006, 0.009))
        accentTrim.addBox(center: SIMD3<Float>(0.085, barY, barZ), size: SIMD3<Float>(0.018, 0.006, 0.009))
    }

    // MARK: - Recessed Glare-Shield & MFD Dash Coaming

    private static func buildGlareShieldAndMFDs(
        profile: CockpitProfile,
        coaming: inout HullMeshAccumulator,
        bezels: inout HullMeshAccumulator,
        iceTrim: inout HullMeshAccumulator,
        steelTrim: inout HullMeshAccumulator,
        accentTrim: inout HullMeshAccumulator,
        jadeTrim: inout HullMeshAccumulator
    ) {
        let dashWidth = profile.lowerSpreadX * 1.92
        let hoodTilt = simd_quatf(angle: -0.14, axis: SIMD3<Float>(1, 0, 0))

        // Main matte anti-glare forward dash coaming well below eye level (+0.08)
        coaming.addBox(center: SIMD3<Float>(0.0, -0.46, -1.16), size: SIMD3<Float>(dashWidth * 0.78, 0.22, 0.62), rotation: hoodTilt)
        bezels.addBox(center: SIMD3<Float>(0.0, -0.345, -1.04), size: SIMD3<Float>(dashWidth * 0.74, 0.022, 0.14), rotation: hoodTilt)

        // Recessed central tactical MFD housing bezel + micro-status bars
        let mfdTilt = simd_quatf(angle: 0.32, axis: SIMD3<Float>(1, 0, 0))
        bezels.addBox(center: SIMD3<Float>(0.0, -0.375, -0.96), size: SIMD3<Float>(0.42, 0.095, 0.032), rotation: mfdTilt)
        iceTrim.addBox(center: SIMD3<Float>(0.0, -0.336, -0.945), size: SIMD3<Float>(0.34, 0.005, 0.008), rotation: mfdTilt)
        steelTrim.addBox(center: SIMD3<Float>(0.0, -0.352, -0.940), size: SIMD3<Float>(0.24, 0.004, 0.007), rotation: mfdTilt)
        jadeTrim.addBox(center: SIMD3<Float>(-0.14, -0.365, -0.935), size: SIMD3<Float>(0.045, 0.006, 0.008), rotation: mfdTilt)
        accentTrim.addBox(center: SIMD3<Float>(0.14, -0.365, -0.935), size: SIMD3<Float>(0.045, 0.006, 0.008), rotation: mfdTilt)

        // Angled port & starboard auxiliary console wings wrapping into side sills
        for side: Float in [-1.0, 1.0] {
            let yaw = simd_quatf(angle: -side * 0.34, axis: SIMD3<Float>(0, 1, 0))
            let wingRot = simd_mul(yaw, hoodTilt)
            let mfdRot = simd_mul(yaw, mfdTilt)
            let wx = side * (profile.lowerSpreadX * 0.74)

            coaming.addBox(center: SIMD3<Float>(wx, -0.44, -1.02), size: SIMD3<Float>(0.44, 0.19, 0.42), rotation: wingRot)
            bezels.addBox(center: SIMD3<Float>(wx * 0.86, -0.365, -0.94), size: SIMD3<Float>(0.26, 0.075, 0.028), rotation: mfdRot)
            steelTrim.addBox(center: SIMD3<Float>(wx * 0.85, -0.336, -0.922), size: SIMD3<Float>(0.20, 0.005, 0.008), rotation: mfdRot)
            let pipCenter = SIMD3<Float>(wx * 0.85 - side * 0.075, -0.352, -0.916)
            let pipSize = SIMD3<Float>(0.028, 0.006, 0.008)
            if side < 0 {
                jadeTrim.addBox(center: pipCenter, size: pipSize, rotation: mfdRot)
            } else {
                accentTrim.addBox(center: pipCenter, size: pipSize, rotation: mfdRot)
            }
        }
    }

    // MARK: - Subtle Instrument Bounce Light

    private static func attachBounceLight(to parent: Entity) {
        let lightEntity = Entity()
        lightEntity.name = "CockpitInstrumentBounceLight"
        var bounce = PointLightComponent()
        bounce.color = UIColor(red: 0.76, green: 0.86, blue: 0.96, alpha: 1.0)
        bounce.intensity = 95.0
        bounce.attenuationRadius = 2.4
        lightEntity.components.set(bounce)
        lightEntity.position = SIMD3<Float>(0.0, -0.22, -0.84)
        parent.addChild(lightEntity)
    }

    private static func lerp(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        a + (b - a) * t
    }
}
