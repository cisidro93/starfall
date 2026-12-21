import Foundation
import RealityKit
import UIKit
import simd
import StarfallGalaxy

@MainActor
enum PlanetaryGraphicsBuilder {

    static let cloudShellEntityName = "PlanetCloudShell"
    static let outerAtmoLimbEntityName = "PlanetAtmoOuterLimb"

    // MARK: - Sun & Corona

    static func makeSunEntity(worldPosition: SIMD3<Double>, trueRadiusMetres: Double) -> (Entity, ModelEntity, ModelEntity, ModelEntity) {
        let container = Entity()
        container.name = "PlanetProxy_Sun"
        container.components.set(PlanetaryBodyComponent(bodyName: "Sol", worldPosition: worldPosition, trueRadiusMetres: trueRadiusMetres, proxyDistanceMetres: 3_600.0))

        let sunDir = simd_normalize(SIMD3<Float>(Float(worldPosition.x), Float(worldPosition.y), Float(worldPosition.z)))

        let core = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.0), materials: [makePhotosphereMaterial(tint: UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 1.0))])
        core.name = "SunPhotosphereCore"
        container.addChild(core)

        let innerMesh = makeCoronaQuadMesh(name: "SunInnerCoronaQuad", halfExtent: 2.55, facingDirection: -sunDir, centerOffset: sunDir * 0.04)
            ?? MeshResource.generateSphere(radius: 1.65)
        let innerGlow = ModelEntity(mesh: innerMesh, materials: [makeCoronaMaterial(tint: UIColor(red: 1.0, green: 0.82, blue: 0.42, alpha: 1.0), opacity: 0.72, isInner: true)])
        innerGlow.name = "SunInnerCorona"
        container.addChild(innerGlow)

        let outerMesh = makeCoronaQuadMesh(name: "SunOuterCoronaQuad", halfExtent: 5.10, facingDirection: -sunDir, centerOffset: sunDir * 0.24)
            ?? MeshResource.generateSphere(radius: 2.8)
        let outerGlow = ModelEntity(mesh: outerMesh, materials: [makeCoronaMaterial(tint: UIColor(red: 1.0, green: 0.62, blue: 0.22, alpha: 1.0), opacity: 0.46, isInner: false)])
        outerGlow.name = "SunOuterCorona"
        container.addChild(outerGlow)

        return (container, core, innerGlow, outerGlow)
    }

    static func applyStarVisuals(to env: SolSceneBuilder.BuiltSolEnvironment, stellarClass: StellarClass) {
        let coreColor: UIColor
        let innerColor: UIColor
        let outerColor: UIColor
        let lightColor: UIColor
        let lightIntensity: Float

        switch stellarClass {
        case .O, .B, .A:
            coreColor = UIColor(red: 0.86, green: 0.94, blue: 1.00, alpha: 1.0)
            innerColor = UIColor(red: 0.48, green: 0.80, blue: 1.00, alpha: 1.0)
            outerColor = UIColor(red: 0.24, green: 0.56, blue: 0.98, alpha: 1.0)
            lightColor = UIColor(red: 0.88, green: 0.94, blue: 1.00, alpha: 1.0)
            lightIntensity = 5_400
        case .F, .G:
            coreColor = UIColor(red: 1.00, green: 0.96, blue: 0.84, alpha: 1.0)
            innerColor = UIColor(red: 1.00, green: 0.82, blue: 0.42, alpha: 1.0)
            outerColor = UIColor(red: 1.00, green: 0.60, blue: 0.20, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.96, blue: 0.89, alpha: 1.0)
            lightIntensity = 4_800
        case .K:
            coreColor = UIColor(red: 1.00, green: 0.80, blue: 0.50, alpha: 1.0)
            innerColor = UIColor(red: 1.00, green: 0.56, blue: 0.22, alpha: 1.0)
            outerColor = UIColor(red: 0.92, green: 0.34, blue: 0.12, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.84, blue: 0.64, alpha: 1.0)
            lightIntensity = 4_200
        default:
            coreColor = UIColor(red: 1.00, green: 0.50, blue: 0.34, alpha: 1.0)
            innerColor = UIColor(red: 0.96, green: 0.28, blue: 0.18, alpha: 1.0)
            outerColor = UIColor(red: 0.80, green: 0.14, blue: 0.10, alpha: 1.0)
            lightColor = UIColor(red: 1.00, green: 0.70, blue: 0.58, alpha: 1.0)
            lightIntensity = 3_600
        }

        env.sunCoreEntity.model?.materials = [makePhotosphereMaterial(tint: coreColor)]
        env.sunInnerGlowEntity.model?.materials = [makeCoronaMaterial(tint: innerColor, opacity: 0.74, isInner: true)]
        env.sunOuterGlowEntity.model?.materials = [makeCoronaMaterial(tint: outerColor, opacity: 0.48, isInner: false)]
        env.sunLightEntity.components.set(DirectionalLightComponent(color: lightColor, intensity: lightIntensity))
    }

    // MARK: - Primary Planet, Cloud Shell, Atmosphere & Annular Rings

    static func makeEarthEntity(
        worldPosition: SIMD3<Double>,
        trueRadiusMetres: Double
    ) -> (Entity, ModelEntity, ModelEntity, ModelEntity) {
        let container = Entity()
        container.name = "PlanetProxy_Earth"
        container.components.set(
            PlanetaryBodyComponent(
                bodyName: "Earth",
                worldPosition: worldPosition,
                trueRadiusMetres: trueRadiusMetres,
                proxyDistanceMetres: 2_200.0
            )
        )

        let terranTex = SolSceneBuilder.loadAssetTexture("tex_planet_terran")
            ?? ProceduralSpaceTextures.proceduralEarthTexture()
        let globe = ModelEntity(
            mesh: MeshResource.generateSphere(radius: 1.0),
            materials: [makeTerranPlanetMaterial(tint: .white, texture: terranTex)]
        )
        globe.name = "PrimaryPlanetGlobe"
        globe.orientation = simd_quatf(angle: 0.41, axis: simd_normalize(SIMD3<Float>(0.2, 1.0, 0.3)))
        container.addChild(globe)

        if let cloudTex = ProceduralSpaceTextures.terranCloudTexture() {
            var cloudMat = PhysicallyBasedMaterial()
            cloudMat.baseColor = .init(tint: .white, texture: .init(cloudTex))
            cloudMat.roughness = .init(floatLiteral: 0.90)
            cloudMat.metallic = .init(floatLiteral: 0.0)
            cloudMat.blending = .transparent(opacity: .init(floatLiteral: 0.68))

            let cloudShell = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.013), materials: [cloudMat])
            cloudShell.name = cloudShellEntityName
            startSlowCloudRotation(on: cloudShell)
            globe.addChild(cloudShell)
        }

        // Two-step Rayleigh atmospheric limb halo (thin inner haze + feathered outer rim).
        let defaultAtmo = UIColor(red: 0.34, green: 0.68, blue: 0.98, alpha: 1.0)
        let atmo = ModelEntity(
            mesh: MeshResource.generateSphere(radius: 1.022),
            materials: [makeTransparentUnlit(color: defaultAtmo, opacity: 0.11)]
        )
        atmo.name = "PrimaryPlanetAtmosphere"

        let outerLimb = ModelEntity(
            mesh: MeshResource.generateSphere(radius: 1.046),
            materials: [makeTransparentUnlit(color: defaultAtmo, opacity: 0.055)]
        )
        outerLimb.name = outerAtmoLimbEntityName
        atmo.addChild(outerLimb)
        container.addChild(atmo)

        // True procedural flat annular ring mesh with radial UVs and multi-band Cassini/Encke texture.
        let ringMesh = makeAnnularRingMesh(innerRadius: 1.32, outerRadius: 2.38, segments: 96)
            ?? MeshResource.generateBox(size: SIMD3<Float>(3.6, 0.012, 3.6), cornerRadius: 1.75)
        let ringEntity = ModelEntity(
            mesh: ringMesh,
            materials: [makePlanetaryRingMaterial(tint: UIColor(red: 0.92, green: 0.85, blue: 0.74, alpha: 1.0))]
        )
        ringEntity.name = "PrimaryPlanetAnnularRing"
        ringEntity.orientation = simd_quatf(angle: 0.42, axis: simd_normalize(SIMD3<Float>(1.0, 0.18, 0.36)))
        ringEntity.isEnabled = false
        container.addChild(ringEntity)

        let blenderRoot = Entity()
        blenderRoot.name = "BlenderPlanetRoot"
        container.addChild(blenderRoot)
        if let terranModel = StarfallAssetLoader.clone(named: "planet_terran") {
            blenderRoot.addChild(terranModel)
            globe.isEnabled = false
        }

        return (container, globe, atmo, ringEntity)
    }

    static func applyPrimaryPlanetVisuals(to env: SolSceneBuilder.BuiltSolEnvironment, system: StarSystem) {
        let terranTex = SolSceneBuilder.loadAssetTexture("tex_planet_terran")
            ?? ProceduralSpaceTextures.proceduralEarthTexture()
        let gasTex = SolSceneBuilder.loadAssetTexture("tex_planet_gas_giant")
        let volcanicTex = SolSceneBuilder.loadAssetTexture("tex_planet_volcanic")

        let planetMat: PhysicallyBasedMaterial
        let atmoColor: UIColor
        let ringTint: UIColor
        let showClouds: Bool
        let showRings: Bool
        let desiredUSDZ: String
        let disableProceduralRings: Bool

        let primaryBody = (system.name == "Sol")
            ? system.bodies.first(where: { $0.name == "Earth" })
            : system.bodies.first

        if system.name == "Sol" {
            planetMat = makeTerranPlanetMaterial(tint: .white, texture: terranTex)
            atmoColor = UIColor(red: 0.34, green: 0.68, blue: 0.98, alpha: 1.0)
            ringTint = UIColor(red: 0.90, green: 0.84, blue: 0.74, alpha: 1.0)
            showClouds = true; showRings = false
            desiredUSDZ = "planet_terran"; disableProceduralRings = false
        } else if let body = primaryBody {
            switch body.kind {
            case .gasGiant:
                planetMat = makeGasGiantMaterial(
                    tint: .white,
                    fallbackColor: UIColor(red: 0.80, green: 0.58, blue: 0.34, alpha: 1.0),
                    texture: gasTex
                )
                atmoColor = UIColor(red: 0.96, green: 0.76, blue: 0.46, alpha: 1.0)
                ringTint = UIColor(red: 0.95, green: 0.85, blue: 0.68, alpha: 1.0)
                showClouds = false; showRings = body.hasRings
                desiredUSDZ = "planet_gas_ringed"; disableProceduralRings = true
            case .iceGiant:
                planetMat = makeGasGiantMaterial(
                    tint: UIColor(red: 0.58, green: 0.84, blue: 0.98, alpha: 1.0),
                    fallbackColor: UIColor(red: 0.24, green: 0.58, blue: 0.84, alpha: 1.0),
                    texture: gasTex
                )
                atmoColor = UIColor(red: 0.42, green: 0.80, blue: 0.98, alpha: 1.0)
                ringTint = UIColor(red: 0.78, green: 0.88, blue: 0.98, alpha: 1.0)
                showClouds = false; showRings = body.hasRings
                desiredUSDZ = "planet_gas_ringed"; disableProceduralRings = true
            case .metalRich, .rocky where body.temperatureK > 450.0:
                planetMat = makeVolcanicPlanetMaterial(texture: volcanicTex)
                atmoColor = UIColor(red: 0.96, green: 0.40, blue: 0.18, alpha: 1.0)
                ringTint = UIColor(red: 0.72, green: 0.52, blue: 0.42, alpha: 1.0)
                showClouds = false; showRings = body.hasRings
                desiredUSDZ = "planet_volcanic"; disableProceduralRings = true
            case .earthLike, .waterWorld:
                planetMat = makeTerranPlanetMaterial(
                    tint: UIColor(red: 0.72, green: 0.92, blue: 0.94, alpha: 1.0),
                    texture: terranTex
                )
                atmoColor = UIColor(red: 0.34, green: 0.72, blue: 0.92, alpha: 1.0)
                ringTint = UIColor(red: 0.82, green: 0.88, blue: 0.94, alpha: 1.0)
                showClouds = true; showRings = body.hasRings
                desiredUSDZ = "planet_terran"; disableProceduralRings = false
            default:
                planetMat = makeTerranPlanetMaterial(
                    tint: UIColor(red: 0.76, green: 0.80, blue: 0.86, alpha: 1.0),
                    texture: SolSceneBuilder.loadAssetTexture("tex_moon_cratered") ?? terranTex
                )
                atmoColor = UIColor(red: 0.56, green: 0.68, blue: 0.82, alpha: 1.0)
                ringTint = UIColor(red: 0.80, green: 0.86, blue: 0.94, alpha: 1.0)
                showClouds = false; showRings = body.hasRings
                desiredUSDZ = "planet_moon"; disableProceduralRings = false
            }
        } else {
            planetMat = makeVolcanicPlanetMaterial(texture: volcanicTex)
            atmoColor = UIColor(red: 0.96, green: 0.40, blue: 0.18, alpha: 1.0)
            ringTint = UIColor(red: 0.72, green: 0.52, blue: 0.42, alpha: 1.0)
            showClouds = false; showRings = false
            desiredUSDZ = "planet_moon"; disableProceduralRings = true
        }

        env.primaryPlanetModelEntity.model?.materials = [planetMat]
        env.primaryPlanetModelEntity.findEntity(named: cloudShellEntityName)?.isEnabled = showClouds
        env.primaryPlanetAtmoEntity.model?.materials = [makeTransparentUnlit(color: atmoColor, opacity: 0.11)]

        if let outerLimb = env.primaryPlanetAtmoEntity.findEntity(named: outerAtmoLimbEntityName) as? ModelEntity {
            outerLimb.model?.materials = [makeTransparentUnlit(color: atmoColor, opacity: 0.055)]
        }

        if let container = env.primaryPlanetModelEntity.parent,
           let blenderRoot = container.findEntity(named: "BlenderPlanetRoot"),
           let planetModel = StarfallAssetLoader.clone(named: desiredUSDZ) {
            blenderRoot.children.removeAll()
            blenderRoot.addChild(planetModel)
            env.primaryPlanetModelEntity.isEnabled = false
            if disableProceduralRings {
                env.primaryPlanetRingEntity.isEnabled = false
            } else {
                env.primaryPlanetRingEntity.isEnabled = showRings
                if showRings {
                    env.primaryPlanetRingEntity.model?.materials = [makePlanetaryRingMaterial(tint: ringTint)]
                }
            }
        } else {
            env.primaryPlanetModelEntity.isEnabled = true
            env.primaryPlanetRingEntity.isEnabled = showRings
            if showRings {
                env.primaryPlanetRingEntity.model?.materials = [makePlanetaryRingMaterial(tint: ringTint)]
            }
        }
    }

    // MARK: - Cratered Moon

    static func makeMoonEntity(worldPosition: SIMD3<Double>, trueRadiusMetres: Double) -> Entity {
        let container = Entity()
        container.name = "PlanetProxy_Moon"
        container.components.set(PlanetaryBodyComponent(bodyName: "Moon", worldPosition: worldPosition, trueRadiusMetres: trueRadiusMetres, proxyDistanceMetres: 2_900.0))

        if let moonUSDZ = StarfallAssetLoader.clone(named: "planet_moon") {
            moonUSDZ.name = "CrateredMoonUSDZ"
            container.addChild(moonUSDZ)
            return container
        }

        var moonMat = PhysicallyBasedMaterial()
        if let moonTex = SolSceneBuilder.loadAssetTexture("tex_moon_cratered") {
            moonMat.baseColor = .init(tint: .white, texture: .init(moonTex))
        } else {
            moonMat.baseColor = .init(tint: UIColor(red: 0.66, green: 0.67, blue: 0.70, alpha: 1.0))
        }
        moonMat.roughness = .init(floatLiteral: 0.95)
        moonMat.metallic = .init(floatLiteral: 0.0)

        let moonModel = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.0), materials: [moonMat])
        moonModel.name = "CrateredMoonGlobe"
        container.addChild(moonModel)
        return container
    }

    // MARK: - Material & Geometry Helpers

    private static func makePhotosphereMaterial(tint: UIColor) -> UnlitMaterial {
        var mat = UnlitMaterial()
        if let tex = ProceduralSpaceTextures.solarPhotosphereTexture() {
            mat.color = .init(tint: tint, texture: .init(tex))
        } else {
            mat.color = .init(tint: tint)
        }
        return mat
    }

    private static func makeCoronaMaterial(tint: UIColor, opacity: Float, isInner: Bool) -> UnlitMaterial {
        var mat = UnlitMaterial()
        if let tex = ProceduralSpaceTextures.coronaGlowTexture(isInner: isInner) {
            mat.color = .init(tint: tint, texture: .init(tex))
        } else {
            mat.color = .init(tint: tint)
        }
        mat.blending = .transparent(opacity: .init(floatLiteral: opacity))
        return mat
    }

    private static func makeTransparentUnlit(color: UIColor, opacity: Float) -> UnlitMaterial {
        var mat = UnlitMaterial(color: color)
        mat.blending = .transparent(opacity: .init(floatLiteral: opacity))
        return mat
    }

    private static func makeTerranPlanetMaterial(tint: UIColor, texture: TextureResource?) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let texture {
            mat.baseColor = .init(tint: tint, texture: .init(texture))
        } else {
            mat.baseColor = .init(tint: UIColor(red: 0.14, green: 0.42, blue: 0.78, alpha: 1.0))
        }
        mat.roughness = .init(floatLiteral: 0.56)
        mat.metallic = .init(floatLiteral: 0.04)
        mat.clearcoat = .init(floatLiteral: 0.34)
        mat.clearcoatRoughness = .init(floatLiteral: 0.18)
        return mat
    }

    private static func makeGasGiantMaterial(
        tint: UIColor,
        fallbackColor: UIColor,
        texture: TextureResource?
    ) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let texture {
            mat.baseColor = .init(tint: tint, texture: .init(texture))
        } else {
            mat.baseColor = .init(tint: fallbackColor)
        }
        mat.roughness = .init(floatLiteral: 0.80)
        mat.metallic = .init(floatLiteral: 0.02)
        mat.clearcoat = .init(floatLiteral: 0.10)
        mat.clearcoatRoughness = .init(floatLiteral: 0.44)
        return mat
    }

    private static func makeVolcanicPlanetMaterial(texture: TextureResource?) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let texture {
            mat.baseColor = .init(tint: .white, texture: .init(texture))
            mat.emissiveColor = .init(color: UIColor(red: 0.96, green: 0.32, blue: 0.08, alpha: 1.0), texture: .init(texture))
            mat.emissiveIntensity = 0.24
        } else {
            mat.baseColor = .init(tint: UIColor(red: 0.56, green: 0.18, blue: 0.12, alpha: 1.0))
        }
        mat.roughness = .init(floatLiteral: 0.86)
        mat.metallic = .init(floatLiteral: 0.08)
        return mat
    }

    private static func makePlanetaryRingMaterial(tint: UIColor) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let ringTex = ProceduralSpaceTextures.planetaryRingTexture() {
            mat.baseColor = .init(tint: tint, texture: .init(ringTex))
            mat.emissiveColor = .init(color: tint, texture: .init(ringTex))
            mat.emissiveIntensity = 0.38
        } else {
            mat.baseColor = .init(tint: tint)
        }
        mat.roughness = .init(floatLiteral: 0.72)
        mat.metallic = .init(floatLiteral: 0.04)
        mat.blending = .transparent(opacity: .init(floatLiteral: 0.92))
        return mat
    }

    /// Generates a flat double-sided annular ring mesh in the XZ plane with radial UVs (u: 0 inner -> 1 outer).
    private static func makeAnnularRingMesh(innerRadius: Float, outerRadius: Float, segments: Int) -> MeshResource? {
        let ringVerts = (segments + 1) * 2
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(ringVerts * 2)
        normals.reserveCapacity(ringVerts * 2)
        uvs.reserveCapacity(ringVerts * 2)
        indices.reserveCapacity(segments * 12)

        for face in 0..<2 {
            let isTop = face == 0
            let normal = SIMD3<Float>(0, isTop ? 1 : -1, 0)
            let baseVertex = UInt32(positions.count)

            for i in 0...segments {
                let v = Float(i) / Float(segments)
                let angle = v * 2.0 * .pi
                let ca = cos(angle)
                let sa = sin(angle)
                positions.append(SIMD3<Float>(ca * innerRadius, 0, sa * innerRadius))
                positions.append(SIMD3<Float>(ca * outerRadius, 0, sa * outerRadius))
                normals.append(normal); normals.append(normal)
                uvs.append(SIMD2<Float>(0.0, v)); uvs.append(SIMD2<Float>(1.0, v))
            }

            for i in 0..<UInt32(segments) {
                let i0 = baseVertex + i * 2
                let o0 = i0 + 1
                let i1 = i0 + 2
                let o1 = i0 + 3
                indices.append(contentsOf: isTop ? [i0, i1, o0, o0, i1, o1] : [i0, o0, i1, o0, o1, i1])
            }
        }

        var descriptor = MeshDescriptor(name: "ProceduralAnnularRing")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    private static func makeCoronaQuadMesh(
        name: String,
        halfExtent: Float,
        facingDirection: SIMD3<Float>,
        centerOffset: SIMD3<Float>
    ) -> MeshResource? {
        let normal = simd_normalize(facingDirection)
        let refUp: SIMD3<Float> = abs(normal.y) > 0.9 ? SIMD3<Float>(1, 0, 0) : SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(refUp, normal))
        let up = simd_cross(normal, right)

        let rVec = right * halfExtent
        let uVec = up * halfExtent
        let p0 = centerOffset - rVec + uVec
        let p1 = centerOffset + rVec + uVec
        let p2 = centerOffset + rVec - uVec
        let p3 = centerOffset - rVec - uVec
        let positions: [SIMD3<Float>] = [p0, p1, p2, p3]
        let uvs: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0), SIMD2<Float>(1, 0), SIMD2<Float>(1, 1), SIMD2<Float>(0, 1)
        ]
        let indices: [UInt32] = [0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2]

        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    private static func startSlowCloudRotation(on cloudShell: ModelEntity) {
        let axis = SIMD3<Float>(0, 1, 0)
        let q0 = Transform(rotation: simd_quatf(angle: 0.0, axis: axis))
        let q1 = Transform(rotation: simd_quatf(angle: (2.0 * .pi) / 3.0, axis: axis))
        let q2 = Transform(rotation: simd_quatf(angle: (4.0 * .pi) / 3.0, axis: axis))

        let s1 = FromToByAnimation<Transform>(from: q0, to: q1, duration: 60.0, timing: .linear, bindTarget: .transform)
        let s2 = FromToByAnimation<Transform>(from: q1, to: q2, duration: 60.0, timing: .linear, bindTarget: .transform)
        let s3 = FromToByAnimation<Transform>(from: q2, to: q0, duration: 60.0, timing: .linear, bindTarget: .transform)

        guard let r1 = try? AnimationResource.generate(with: s1),
              let r2 = try? AnimationResource.generate(with: s2),
              let r3 = try? AnimationResource.generate(with: s3),
              let seq = try? AnimationResource.sequence(with: [r1, r2, r3]) else {
            return
        }
        cloudShell.playAnimation(seq.repeat(duration: .infinity))
    }
}
