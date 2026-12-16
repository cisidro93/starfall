import Foundation
import RealityKit
import UIKit
import CoreGraphics
import simd
import StarfallGalaxy

@MainActor
enum PlanetaryGraphicsBuilder {

    // MARK: - Sun, Earth & Moon

    static func makeSunEntity(
        worldPosition: SIMD3<Double>,
        trueRadiusMetres: Double
    ) -> (Entity, ModelEntity, ModelEntity, ModelEntity) {
        let container = Entity()
        container.name = "PlanetProxy_Sun"
        container.components.set(
            PlanetaryBodyComponent(
                bodyName: "Sol",
                worldPosition: worldPosition,
                trueRadiusMetres: trueRadiusMetres,
                proxyDistanceMetres: 3_600.0
            )
        )

        let coreMesh = MeshResource.generateSphere(radius: 1.0)
        let coreMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.96, blue: 0.82, alpha: 1.0))
        let core = ModelEntity(mesh: coreMesh, materials: [coreMat])
        container.addChild(core)

        let innerGlowMesh = MeshResource.generateSphere(radius: 1.65)
        var innerGlowMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.80, blue: 0.35, alpha: 1.0))
        innerGlowMat.blending = .transparent(opacity: .init(floatLiteral: 0.38))
        let innerGlow = ModelEntity(mesh: innerGlowMesh, materials: [innerGlowMat])
        container.addChild(innerGlow)

        let outerGlowMesh = MeshResource.generateSphere(radius: 2.8)
        var outerGlowMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.58, blue: 0.16, alpha: 1.0))
        outerGlowMat.blending = .transparent(opacity: .init(floatLiteral: 0.16))
        let outerGlow = ModelEntity(mesh: outerGlowMesh, materials: [outerGlowMat])
        container.addChild(outerGlow)

        return (container, core, innerGlow, outerGlow)
    }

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

        let sphereMesh = MeshResource.generateSphere(radius: 1.0)
        var earthMaterial = SimpleMaterial()
        if let tex = SolSceneBuilder.loadAssetTexture("tex_planet_terran") ?? makeProceduralEarthTexture(width: 256, height: 128) {
            earthMaterial.color = .init(tint: .white, texture: .init(tex))
        } else {
            earthMaterial.color = .init(tint: UIColor(red: 0.14, green: 0.42, blue: 0.78, alpha: 1.0))
        }
        earthMaterial.roughness = .init(floatLiteral: 0.65)
        earthMaterial.metallic = .init(floatLiteral: 0.08)

        let globe = ModelEntity(mesh: sphereMesh, materials: [earthMaterial])
        globe.orientation = simd_quatf(angle: 0.41, axis: simd_normalize(SIMD3<Float>(0.2, 1.0, 0.3)))
        container.addChild(globe)

        let atmoMesh = MeshResource.generateSphere(radius: 1.032)
        var atmoMat = UnlitMaterial(color: UIColor(red: 0.32, green: 0.72, blue: 1.0, alpha: 1.0))
        atmoMat.blending = .transparent(opacity: .init(floatLiteral: 0.18))
        let atmo = ModelEntity(mesh: atmoMesh, materials: [atmoMat])
        container.addChild(atmo)

        // Procedural 3D Planetary Ring disc (enabled when jumping to ringed star systems)
        let ringMesh = MeshResource.generateBox(size: SIMD3<Float>(3.6, 0.015, 3.6), cornerRadius: 1.75)
        var ringMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.76, blue: 0.56, alpha: 1.0))
        ringMat.blending = .transparent(opacity: .init(floatLiteral: 0.36))
        let ringEntity = ModelEntity(mesh: ringMesh, materials: [ringMat])
        ringEntity.orientation = simd_quatf(angle: 0.38, axis: simd_normalize(SIMD3<Float>(1.0, 0.2, 0.4)))
        ringEntity.isEnabled = false
        container.addChild(ringEntity)

        return (container, globe, atmo, ringEntity)
    }

    static func makeMoonEntity(worldPosition: SIMD3<Double>, trueRadiusMetres: Double) -> Entity {
        let container = Entity()
        container.name = "PlanetProxy_Moon"
        container.components.set(
            PlanetaryBodyComponent(
                bodyName: "Moon",
                worldPosition: worldPosition,
                trueRadiusMetres: trueRadiusMetres,
                proxyDistanceMetres: 2_900.0
            )
        )

        let sphereMesh = MeshResource.generateSphere(radius: 1.0)
        var moonMaterial = SimpleMaterial()
        if let moonTex = SolSceneBuilder.loadAssetTexture("tex_moon_cratered") {
            moonMaterial.color = .init(tint: .white, texture: .init(moonTex))
        } else {
            moonMaterial.color = .init(tint: UIColor(red: 0.68, green: 0.69, blue: 0.72, alpha: 1.0))
        }
        moonMaterial.roughness = .init(floatLiteral: 0.92)
        moonMaterial.metallic = .init(floatLiteral: 0.0)
        let moonModel = ModelEntity(mesh: sphereMesh, materials: [moonMaterial])
        container.addChild(moonModel)

        return container
    }

    static func makeProceduralEarthTexture(width: Int, height: Int) -> TextureResource? {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)

        for py in 0..<height {
            let v = Double(py) / Double(height - 1)
            let lat = (0.5 - v) * .pi
            let cosLat = cos(lat)
            let sinLat = sin(lat)
            let absLat = abs(lat)

            for px in 0..<width {
                let u = Double(px) / Double(width)
                let lon = u * 2.0 * .pi

                let nx = cosLat * cos(lon)
                let ny = sinLat
                let nz = cosLat * sin(lon)

                let n1 = sin(nx * 2.6 + 0.4) * cos(ny * 2.9 - 0.3) + cos(nz * 2.4 + 1.1)
                let n2 = 0.5 * sin(nx * 6.2 - nz * 4.8) * cos(ny * 5.5 + 0.7)
                let n3 = 0.25 * cos(nx * 13.0 + ny * 11.0 - nz * 9.0)
                let elevation = (n1 + n2 + n3) * 0.45

                let cloudWave = sin(lon * 5.0 + sin(lat * 4.0) * 1.6) * cos(lat * 6.5 + cos(lon * 3.0))
                let cloud = max(0.0, cloudWave - 0.28) * 0.85

                var r: Double
                var g: Double
                var b: Double

                if absLat > 1.25 - elevation * 0.12 {
                    r = 0.90; g = 0.94; b = 0.98
                } else if elevation > 0.12 {
                    let h = min(1.0, (elevation - 0.12) / 0.65)
                    r = 0.16 + 0.42 * h
                    g = 0.42 + 0.14 * (1.0 - abs(h - 0.4))
                    b = 0.14 + 0.08 * h
                } else {
                    let shelf = max(0.0, (elevation + 0.25) / 0.37)
                    r = 0.04 + 0.06 * shelf
                    g = 0.16 + 0.24 * shelf
                    b = 0.44 + 0.28 * shelf
                }

                r = min(1.0, r * (1.0 - cloud) + 0.96 * cloud)
                g = min(1.0, g * (1.0 - cloud) + 0.98 * cloud)
                b = min(1.0, b * (1.0 - cloud) + 1.00 * cloud)

                let idx = (py * width + px) * 4
                pixels[idx + 0] = UInt8((r * 255.0).rounded())
                pixels[idx + 1] = UInt8((g * 255.0).rounded())
                pixels[idx + 2] = UInt8((b * 255.0).rounded())
                pixels[idx + 3] = 255
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cgImage = CGImage(
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: width * 4,
                  space: colorSpace,
                  bitmapInfo: bitmapInfo,
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              ) else {
            return nil
        }

        return try? TextureResource(image: cgImage, options: .init(semantic: .color))
    }
}
