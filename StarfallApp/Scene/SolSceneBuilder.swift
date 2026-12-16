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

        // 1. High-contrast hard space directional sunlight + cool planetary earthshine rim bounce
        let sunLightEntity = Entity()
        sunLightEntity.name = "SolDirectionalLight"
        let dirLight = DirectionalLightComponent(
            color: UIColor(red: 1.0, green: 0.96, blue: 0.89, alpha: 1.0),
            intensity: 4_800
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
            color: UIColor(red: 0.22, green: 0.44, blue: 0.78, alpha: 1.0),
            intensity: 440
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

        // 3. Build Gagarin Gateway industrial ring station 900 m ahead of player spawn
        let stationWorldPos = SIMD3<Double>(0.0, 0.0, -900.0)
        let (stationEntity, rotatingWheel) = StationArchitectureBuilder.makeRingStationEntity(
            name: stationTitle,
            worldPosition: stationWorldPos
        )
        root.addChild(stationEntity)

        // 4. Build framed industrial approach-corridor beacon pylons leading to the docking aperture
        StationArchitectureBuilder.makeApproachBuoys(into: root, stationWorldPos: stationWorldPos)

        // 5. Build subtle ice-white/steel space-dust speed reference motes around player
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

    /// Dynamically re-themes the 3D star photosphere/corona, hard space lighting, primary planet,
    /// cloud deck, atmosphere, and annular ring system when jumping to a new star system.
    static func applySystemVisuals(to env: inout BuiltSolEnvironment, system: StarSystem) {
        let star = system.stars.first!
        let stnName = system.settlement?.stations.first?.name ?? "\(system.name) Gateway"
        env.stationName = stnName

        PlanetaryGraphicsBuilder.applyStarVisuals(to: env, stellarClass: star.stellarClass)
        PlanetaryGraphicsBuilder.applyPrimaryPlanetVisuals(to: env, system: system)
    }
}
