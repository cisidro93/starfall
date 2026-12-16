import Foundation
import RealityKit
import UIKit
import CoreGraphics
import simd
import StarfallGalaxy

@MainActor
enum SolSceneBuilder {

    private static var textureCache: [String: TextureResource] = [:]

    static func loadAssetTexture(_ name: String) -> TextureResource? {
        if let cached = textureCache[name] {
            return cached
        }
        guard let uiImage = UIImage(named: name),
              let cgImage = uiImage.cgImage,
              let tex = try? TextureResource(image: cgImage, options: .init(semantic: .color)) else {
            return nil
        }
        textureCache[name] = tex
        return tex
    }

    struct BuiltSolEnvironment {
        let stationEntity: Entity
        let rotatingWheelEntity: Entity
        let sunCoreEntity: ModelEntity
        let sunInnerGlowEntity: ModelEntity
        let sunOuterGlowEntity: ModelEntity
        let sunLightEntity: Entity
        let primaryPlanetModelEntity: ModelEntity
        let primaryPlanetAtmoEntity: ModelEntity
        let primaryPlanetRingEntity: ModelEntity
        let planetaryEntities: [Entity]
        let dustParticles: [Entity]
        let dustOffsets: [SIMD3<Float>]
        var stationName: String
        let stationWorldPosition: SIMD3<Double>
        let earthWorldPosition: SIMD3<Double>
        let earthRadiusMetres: Double
        let moonWorldPosition: SIMD3<Double>
        let sunWorldPosition: SIMD3<Double>
    }

    static func buildSolEnvironment(into root: Entity) -> BuiltSolEnvironment {
        let galaxy = Galaxy()
        let solSystem = galaxy.system(galaxy.sol.id)!

        let solStar = solSystem.stars.first!
        let earthBody = solSystem.bodies.first { $0.name == "Earth" }!
        let moonBody = earthBody.moons.first { $0.name == "Moon" }!
        let gagarinStation = solSystem.settlement?.stations.first { $0.orbiting == "Earth" }

        let stationTitle = gagarinStation?.name ?? "Gagarin Gateway"

        let earthRadiusM = earthBody.radiusKm * 1_000.0
        let moonRadiusM = moonBody.radiusKm * 1_000.0
        let sunRadiusM = solStar.radiusSolar * 696_340_000.0

        let earthDir = simd_normalize(SIMD3<Double>(-0.48, -0.16, -0.86))
        let earthWorldPos = earthDir * (earthRadiusM + 9_100_000.0)

        let moonDir = simd_normalize(SIMD3<Double>(0.52, 0.22, -0.82))
        let moonWorldPos = earthWorldPos + moonDir * (moonBody.semiMajorAxisKm * 1_000.0)

        let sunDir = simd_normalize(SIMD3<Double>(0.74, 0.32, -0.59))
        let sunWorldPos = sunDir * (earthBody.semiMajorAxisKm * 1_000.0)

        // 1. Directional sunlight aligned with the Star's true direction
        let sunLightEntity = Entity()
        sunLightEntity.name = "SolDirectionalLight"
        let dirLight = DirectionalLightComponent(
            color: UIColor(red: 1.0, green: 0.96, blue: 0.88, alpha: 1.0),
            intensity: 3_200
        )
        sunLightEntity.components.set(dirLight)
        sunLightEntity.look(
            at: .zero,
            from: SIMD3<Float>(Float(sunDir.x), Float(sunDir.y), Float(sunDir.z)) * 10.0,
            relativeTo: nil
        )
        root.addChild(sunLightEntity)

        let earthshineLight = Entity()
        earthshineLight.name = "EarthshineFillLight"
        let fillLight = DirectionalLightComponent(
            color: UIColor(red: 0.25, green: 0.50, blue: 0.85, alpha: 1.0),
            intensity: 380
        )
        earthshineLight.components.set(fillLight)
        earthshineLight.look(
            at: .zero,
            from: SIMD3<Float>(Float(earthDir.x), Float(earthDir.y), Float(earthDir.z)) * 10.0,
            relativeTo: nil
        )
        root.addChild(earthshineLight)

        // 2. Build Sun, Earth, and Moon planetary proxy entities
        var planetaryEntities: [Entity] = []

        let (sunEntity, sunCore, sunInner, sunOuter) = PlanetaryGraphicsBuilder.makeSunEntity(
            worldPosition: sunWorldPos,
            trueRadiusMetres: sunRadiusM
        )
        root.addChild(sunEntity)
        planetaryEntities.append(sunEntity)

        let (earthEntity, earthGlobe, earthAtmo, earthRing) = PlanetaryGraphicsBuilder.makeEarthEntity(
            worldPosition: earthWorldPos,
            trueRadiusMetres: earthRadiusM
        )
        root.addChild(earthEntity)
        planetaryEntities.append(earthEntity)

        let moonEntity = PlanetaryGraphicsBuilder.makeMoonEntity(
            worldPosition: moonWorldPos,
            trueRadiusMetres: moonRadiusM
        )
        root.addChild(moonEntity)
        planetaryEntities.append(moonEntity)

        // 3. Build Gagarin Gateway ring station 900 m ahead of player spawn
        let stationWorldPos = SIMD3<Double>(0.0, 0.0, -900.0)
        let (stationEntity, rotatingWheel) = StationArchitectureBuilder.makeRingStationEntity(
            name: stationTitle,
            worldPosition: stationWorldPos
        )
        root.addChild(stationEntity)

        // 4. Build approach corridor navigation buoys leading toward the docking slot
        StationArchitectureBuilder.makeApproachBuoys(into: root, stationWorldPos: stationWorldPos)

        // 5. Build space-dust speed reference particles around player
        let (dustEntities, dustOffsets) = StationArchitectureBuilder.makeSpaceDustPool(
            into: root,
            count: 75,
            seed: galaxy.seed
        )

        return BuiltSolEnvironment(
            stationEntity: stationEntity,
            rotatingWheelEntity: rotatingWheel,
            sunCoreEntity: sunCore,
            sunInnerGlowEntity: sunInner,
            sunOuterGlowEntity: sunOuter,
            sunLightEntity: sunLightEntity,
            primaryPlanetModelEntity: earthGlobe,
            primaryPlanetAtmoEntity: earthAtmo,
            primaryPlanetRingEntity: earthRing,
            planetaryEntities: planetaryEntities,
            dustParticles: dustEntities,
            dustOffsets: dustOffsets,
            stationName: stationTitle,
            stationWorldPosition: stationWorldPos,
            earthWorldPosition: earthWorldPos,
            earthRadiusMetres: earthRadiusM,
            moonWorldPosition: moonWorldPos,
            sunWorldPosition: sunWorldPos
        )
    }

    /// Dynamically re-themes the 3D star, sunlight, planet, and procedural planetary rings when jumping to a new star system!
    static func applySystemVisuals(to env: inout BuiltSolEnvironment, system: StarSystem) {
        let star = system.stars.first!
        let stnName = system.settlement?.stations.first?.name ?? "\(system.name) Gateway"
        env.stationName = stnName

        let coreColor: UIColor
        let innerColor: UIColor
        let outerColor: UIColor
        let lightColor: UIColor

        switch star.stellarClass {
        case .O, .B, .A:
            // Brilliant Blue-White Star (e.g., Sirius)
            coreColor = UIColor(red: 0.85, green: 0.94, blue: 1.00, alpha: 1.0)
            innerColor = UIColor(red: 0.38, green: 0.78, blue: 1.00, alpha: 1.0)
            outerColor = UIColor(red: 0.18, green: 0.52, blue: 1.00, alpha: 1.0)
            lightColor = UIColor(red: 0.86, green: 0.94, blue: 1.00, alpha: 1.0)
        case .F, .G:
            // Golden-White Solar Star (e.g., Sol, Alpha Centauri A, Tau Ceti)
            coreColor = UIColor(red: 1.00, green: 0.96, blue: 0.82, alpha: 1.0)
            innerColor = UIColor(red: 1.00, green: 0.80, blue: 0.35, alpha: 1.0)
            outerColor = UIColor(red: 1.00, green: 0.58, blue: 0.16, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.96, blue: 0.88, alpha: 1.0)
        case .K:
            // Warm Amber-Orange Star (e.g., Epsilon Eridani, Alpha Centauri B)
            coreColor = UIColor(red: 1.00, green: 0.78, blue: 0.45, alpha: 1.0)
            innerColor = UIColor(red: 1.00, green: 0.52, blue: 0.18, alpha: 1.0)
            outerColor = UIColor(red: 0.90, green: 0.30, blue: 0.10, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.82, blue: 0.62, alpha: 1.0)
        default:
            // Deep Crimson Red Dwarf (e.g., Barnard's Star, Proxima, Wolf 359)
            coreColor = UIColor(red: 1.00, green: 0.46, blue: 0.32, alpha: 1.0)
            innerColor = UIColor(red: 0.98, green: 0.24, blue: 0.16, alpha: 1.0)
            outerColor = UIColor(red: 0.78, green: 0.10, blue: 0.10, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.68, blue: 0.58, alpha: 1.0)
        }

        env.sunCoreEntity.model?.materials = [UnlitMaterial(color: coreColor)]
        var inMat = UnlitMaterial(color: innerColor)
        inMat.blending = .transparent(opacity: .init(floatLiteral: 0.42))
        env.sunInnerGlowEntity.model?.materials = [inMat]

        var outMat = UnlitMaterial(color: outerColor)
        outMat.blending = .transparent(opacity: .init(floatLiteral: 0.18))
        env.sunOuterGlowEntity.model?.materials = [outMat]

        env.sunLightEntity.components.set(
            DirectionalLightComponent(color: lightColor, intensity: 3_200)
        )

        // Update Primary Planet & Procedural Planetary Ring System
        let isSol = system.name == "Sol"
        var planetMat = SimpleMaterial()
        var atmoColor = UIColor(red: 0.32, green: 0.72, blue: 1.0, alpha: 1.0)

        let terranTex = loadAssetTexture("tex_planet_terran") ?? PlanetaryGraphicsBuilder.makeProceduralEarthTexture(width: 256, height: 128)
        let gasTex = loadAssetTexture("tex_planet_gas_giant")
        let volcanicTex = loadAssetTexture("tex_planet_volcanic")

        if isSol, let tex = terranTex {
            planetMat.color = .init(tint: .white, texture: .init(tex))
            env.primaryPlanetRingEntity.isEnabled = false
        } else {
            let seed = Int(system.id.rawValue % 5)
            switch seed {
            case 0:
                // Ringed Azure Ice Giant
                if let tex = gasTex {
                    planetMat.color = .init(tint: UIColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 1.0), texture: .init(tex))
                } else {
                    planetMat.color = .init(tint: UIColor(red: 0.22, green: 0.62, blue: 0.88, alpha: 1.0))
                }
                atmoColor = UIColor(red: 0.40, green: 0.88, blue: 1.0, alpha: 1.0)
                env.primaryPlanetRingEntity.isEnabled = true
            case 1:
                // Crimson Volcanic / Lava World
                if let tex = volcanicTex {
                    planetMat.color = .init(tint: .white, texture: .init(tex))
                } else {
                    planetMat.color = .init(tint: UIColor(red: 0.68, green: 0.22, blue: 0.14, alpha: 1.0))
                }
                atmoColor = UIColor(red: 1.0, green: 0.42, blue: 0.18, alpha: 1.0)
                env.primaryPlanetRingEntity.isEnabled = false
            case 2:
                // Ringed Amber Gas Giant
                if let tex = gasTex {
                    planetMat.color = .init(tint: .white, texture: .init(tex))
                } else {
                    planetMat.color = .init(tint: UIColor(red: 0.82, green: 0.58, blue: 0.32, alpha: 1.0))
                }
                atmoColor = UIColor(red: 1.0, green: 0.78, blue: 0.42, alpha: 1.0)
                env.primaryPlanetRingEntity.isEnabled = true
            case 3:
                // Emerald Frontier Super-Earth
                if let tex = terranTex {
                    planetMat.color = .init(tint: UIColor(red: 0.65, green: 1.0, blue: 0.88, alpha: 1.0), texture: .init(tex))
                } else {
                    planetMat.color = .init(tint: UIColor(red: 0.14, green: 0.54, blue: 0.44, alpha: 1.0))
                }
                atmoColor = UIColor(red: 0.25, green: 0.92, blue: 0.72, alpha: 1.0)
                env.primaryPlanetRingEntity.isEnabled = true
            default:
                // Deep Cobalt Ocean World
                if let tex = terranTex {
                    planetMat.color = .init(tint: UIColor(red: 0.78, green: 0.90, blue: 1.0, alpha: 1.0), texture: .init(tex))
                } else {
                    planetMat.color = .init(tint: UIColor(red: 0.16, green: 0.36, blue: 0.76, alpha: 1.0))
                }
                atmoColor = UIColor(red: 0.35, green: 0.68, blue: 1.0, alpha: 1.0)
                env.primaryPlanetRingEntity.isEnabled = false
            }
        }
        planetMat.roughness = .init(floatLiteral: 0.65)
        planetMat.metallic = .init(floatLiteral: 0.08)
        env.primaryPlanetModelEntity.model?.materials = [planetMat]

        var atmoMat = UnlitMaterial(color: atmoColor)
        atmoMat.blending = .transparent(opacity: .init(floatLiteral: 0.20))
        env.primaryPlanetAtmoEntity.model?.materials = [atmoMat]
    }
}
