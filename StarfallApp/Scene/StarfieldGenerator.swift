import Foundation
import RealityKit
import UIKit
import CoreGraphics
import simd
import StarfallGalaxy

@MainActor
enum StarfieldGenerator {

    private struct StarQuad {
        let direction: SIMD3<Float>
        let angularSize: Float
    }

    private struct StarBatchSpec {
        let name: String
        let stars: [StarQuad]
        let color: UIColor
        let opacity: Float
        let texture: TextureResource?
    }

    private static let namedLandmarkStars: Set<String> = [
        "Betelgeuse", "Antares", "Rigel", "Deneb", "Canopus", "Sirius", "Vega", "Arcturus"
    ]

    /// Creates the procedural starfield skybox entity centred on the origin.
    /// Combines a 1024x512 equirectangular Galactic Milky Way & dust-rift backdrop sphere
    /// with power-law spectral star batches and crisp 4-point diffraction-spike landmarks.
    static func makeSkyboxEntity(seed: UInt64 = Galaxy.defaultSeed) -> Entity {
        let root = Entity()
        root.name = "StarfieldSkybox"

        if let backdrop = makeBackdropSphere(radius: 600.0, seed: seed) {
            root.addChild(backdrop)
        }

        let softTexture = makeStarTexture(size: 64, withSpikes: false)
        let landmarkTexture = makeStarTexture(size: 128, withSpikes: true)

        var landmarkCool: [StarQuad] = []
        var landmarkWarm: [StarQuad] = []
        var spectralBlueWhite: [StarQuad] = []
        var spectralWhite: [StarQuad] = []
        var spectralYellowWhite: [StarQuad] = []
        var spectralAmber: [StarQuad] = []
        var spectralCoralRed: [StarQuad] = []
        var dimFieldStars: [StarQuad] = []
        var milkyWayArmStars: [StarQuad] = []
        var milkyWayCoreStars: [StarQuad] = []

        // 1. Real catalogued stars from StarfallGalaxy in their true sky directions from Sol.
        let galaxy = Galaxy(seed: seed)
        for summary in galaxy.catalogue where summary.id != galaxy.sol.id {
            let p = summary.position
            let raw = SIMD3<Float>(Float(p.x), Float(p.y), Float(p.z))
            let len = simd_length(raw)
            guard len > 0.001 else { continue }
            let dir = raw / len

            let isNamedGiant = namedLandmarkStars.contains(summary.name)
            let isBrightLandmark = summary.distanceFromSol < 42.0
                || summary.primaryClass == .O || summary.primaryClass == .B || isNamedGiant

            if isBrightLandmark {
                let boost: Float = summary.distanceFromSol < 20.0 ? 0.0022 : 0.0
                let quad = StarQuad(direction: dir, angularSize: (isNamedGiant ? 0.0112 : 0.0086) + boost)
                switch summary.primaryClass {
                case .O, .B, .A, .whiteDwarf: landmarkCool.append(quad)
                default: landmarkWarm.append(quad)
                }
            } else {
                let quad = StarQuad(direction: dir, angularSize: 0.0046)
                switch summary.primaryClass {
                case .O, .B: spectralBlueWhite.append(quad)
                case .A, .whiteDwarf: spectralWhite.append(quad)
                case .F, .G: spectralYellowWhite.append(quad)
                case .K: spectralAmber.append(quad)
                default: spectralCoralRed.append(quad)
                }
            }
        }

        // 2. Deterministic procedural all-sky stars with power-law magnitude distribution.
        var rng = SplitMix64(seed: seed ^ 0x57A2_F1E1_D001)

        // 28 crisp landmark stars with 4-point diffraction spikes across the celestial sphere.
        for _ in 0..<28 {
            let dir = randomSphereDirection(rng: &rng)
            let size: Float = 0.0068 + Float(pow(rng.unit(), 2.2)) * 0.0038
            let quad = StarQuad(direction: dir, angularSize: size)
            if rng.chance(0.58) { landmarkCool.append(quad) } else { landmarkWarm.append(quad) }
        }

        // 820 spectral stars following a steep power-law angular size distribution.
        for _ in 0..<820 {
            let dir = randomSphereDirection(rng: &rng)
            let size: Float = 0.0021 + Float(pow(rng.unit(), 2.9)) * 0.0031
            let quad = StarQuad(direction: dir, angularSize: size)
            let roll = rng.unit()
            if roll < 0.13 { spectralBlueWhite.append(quad) }
            else if roll < 0.36 { spectralWhite.append(quad) }
            else if roll < 0.64 { spectralYellowWhite.append(quad) }
            else if roll < 0.85 { spectralAmber.append(quad) }
            else { spectralCoralRed.append(quad) }
        }

        // 1,900 faint pinpoint deep-field stars for astronomical depth.
        for _ in 0..<1_900 {
            let dir = randomSphereDirection(rng: &rng)
            let size: Float = 0.0013 + Float(pow(rng.unit(), 2.6)) * 0.0013
            dimFieldStars.append(StarQuad(direction: dir, angularSize: size))
        }

        // 3. Galactic plane Milky Way stars (2,400 pinpoints clustered along warped y = 0, denser toward +z core).
        let galacticPhase = Float(seed & 0xFFFF) * 0.00031
        for _ in 0..<2_400 {
            let azimuth: Float = rng.chance(0.60)
                ? Float.pi * 0.5 + Float(rng.uniform(-1.05, 1.05))
                : Float(rng.uniform(0.0, 2.0 * .pi))
            let latSpread = Float(rng.uniform(-0.18, 0.18) + rng.uniform(-0.18, 0.18))
            let planeWarp = 0.042 * sin(azimuth * 2.0 + galacticPhase) + 0.022 * cos(azimuth * 3.0 - 0.8)
            let dir = simd_normalize(SIMD3<Float>(cos(azimuth), latSpread - planeWarp, sin(azimuth)))
            let quad = StarQuad(direction: dir, angularSize: 0.0013 + Float(pow(rng.unit(), 3.0)) * 0.0017)

            if dir.z > 0.38 && abs(latSpread) < 0.16 && rng.chance(0.65) {
                milkyWayCoreStars.append(quad)
            } else {
                milkyWayArmStars.append(quad)
            }
        }

        let batches: [StarBatchSpec] = [
            StarBatchSpec(name: "Stars_MilkyWayArm", stars: milkyWayArmStars, color: UIColor(red: 0.72, green: 0.80, blue: 0.94, alpha: 1.0), opacity: 0.48, texture: softTexture),
            StarBatchSpec(name: "Stars_MilkyWayCore", stars: milkyWayCoreStars, color: UIColor(red: 0.98, green: 0.88, blue: 0.72, alpha: 1.0), opacity: 0.54, texture: softTexture),
            StarBatchSpec(name: "Stars_DimField", stars: dimFieldStars, color: UIColor(red: 0.84, green: 0.88, blue: 0.95, alpha: 1.0), opacity: 0.52, texture: softTexture),
            StarBatchSpec(name: "Stars_BlueWhite", stars: spectralBlueWhite, color: UIColor(red: 0.68, green: 0.84, blue: 1.00, alpha: 1.0), opacity: 0.94, texture: softTexture),
            StarBatchSpec(name: "Stars_White", stars: spectralWhite, color: UIColor(red: 0.95, green: 0.97, blue: 1.00, alpha: 1.0), opacity: 0.92, texture: softTexture),
            StarBatchSpec(name: "Stars_YellowWhite", stars: spectralYellowWhite, color: UIColor(red: 1.00, green: 0.95, blue: 0.82, alpha: 1.0), opacity: 0.90, texture: softTexture),
            StarBatchSpec(name: "Stars_Amber", stars: spectralAmber, color: UIColor(red: 1.00, green: 0.82, blue: 0.60, alpha: 1.0), opacity: 0.88, texture: softTexture),
            StarBatchSpec(name: "Stars_CoralRed", stars: spectralCoralRed, color: UIColor(red: 1.00, green: 0.66, blue: 0.50, alpha: 1.0), opacity: 0.86, texture: softTexture),
            StarBatchSpec(name: "Stars_LandmarkCool", stars: landmarkCool, color: UIColor(red: 0.84, green: 0.93, blue: 1.00, alpha: 1.0), opacity: 1.00, texture: landmarkTexture),
            StarBatchSpec(name: "Stars_LandmarkWarm", stars: landmarkWarm, color: UIColor(red: 1.00, green: 0.87, blue: 0.68, alpha: 1.0), opacity: 1.00, texture: landmarkTexture),
        ]

        for (index, batch) in batches.enumerated() {
            // Slight radial offset per layer avoids depth fighting between overlapping sprites.
            if let entity = makeStarBatchEntity(batch: batch, radius: 492.0 - Float(index) * 1.4) {
                root.addChild(entity)
            }
        }

        return root
    }

    private static func randomSphereDirection(rng: inout SplitMix64) -> SIMD3<Float> {
        let z = Float(rng.uniform(-1.0, 1.0))
        let phi = Float(rng.uniform(0.0, 2.0 * .pi))
        let rXY = sqrt(max(0.0, 1.0 - z * z))
        return SIMD3<Float>(rXY * cos(phi), z, rXY * sin(phi))
    }

    private static func makeStarBatchEntity(batch: StarBatchSpec, radius: Float) -> ModelEntity? {
        guard !batch.stars.isEmpty else { return nil }

        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(batch.stars.count * 4)
        uvs.reserveCapacity(batch.stars.count * 4)
        indices.reserveCapacity(batch.stars.count * 12)

        for star in batch.stars {
            let dir = star.direction
            let refUp: SIMD3<Float> = abs(dir.y) > 0.9 ? SIMD3<Float>(1, 0, 0) : SIMD3<Float>(0, 1, 0)
            let right = simd_normalize(simd_cross(refUp, dir))
            let up = simd_cross(dir, right)
            let center = dir * radius
            let half = radius * star.angularSize
            let base = UInt32(positions.count)

            positions.append(center - right * half + up * half)
            positions.append(center + right * half + up * half)
            positions.append(center + right * half - up * half)
            positions.append(center - right * half - up * half)

            uvs.append(contentsOf: [SIMD2<Float>(0, 0), SIMD2<Float>(1, 0), SIMD2<Float>(1, 1), SIMD2<Float>(0, 1)])
            indices.append(contentsOf: [
                base, base + 1, base + 2, base, base + 2, base + 3,
                base, base + 2, base + 1, base, base + 3, base + 2,
            ])
        }

        var descriptor = MeshDescriptor(name: batch.name)
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        guard let mesh = try? MeshResource.generate(from: [descriptor]) else { return nil }

        var material = UnlitMaterial()
        if let texture = batch.texture {
            material.color = .init(tint: batch.color, texture: .init(texture))
        } else {
            material.color = .init(tint: batch.color)
        }
        material.blending = .transparent(opacity: .init(floatLiteral: batch.opacity))

        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = batch.name
        return entity
    }

    /// Generates a crisp radial pinpoint star glow texture in memory (optionally with 4-point diffraction spikes).
    private static func makeStarTexture(size: Int, withSpikes: Bool) -> TextureResource? {
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let half = Float(size) * 0.5

        for py in 0..<size {
            let dy = (Float(py) + 0.5 - half) / half
            let absDy = abs(dy)
            let dy2 = dy * dy

            for px in 0..<size {
                let dx = (Float(px) + 0.5 - half) / half
                let absDx = abs(dx)
                let r2 = dx * dx + dy2
                let r = sqrt(r2)

                var intensity: Float = 0.0
                if r < 1.0 {
                    let edgeFade = max(0.0, 1.0 - r)
                    let core = exp(-r2 * (withSpikes ? 44.0 : 38.0))
                    let halo = (withSpikes ? 0.36 : 0.24) * exp(-r2 * (withSpikes ? 9.5 : 8.5)) * edgeFade * edgeFade
                    intensity = core + halo

                    if withSpikes {
                        let horizSpike = exp(-absDy * 36.0) * exp(-absDx * 3.6) * edgeFade
                        let vertSpike = exp(-absDx * 36.0) * exp(-absDy * 3.6) * edgeFade
                        let diagA = abs(dx + dy) * 0.7071
                        let diagB = abs(dx - dy) * 0.7071
                        let microDiag = (exp(-diagA * 42.0) * exp(-diagB * 8.5) + exp(-diagB * 42.0) * exp(-diagA * 8.5)) * edgeFade
                        intensity += 0.68 * (horizSpike + vertSpike) + 0.14 * microDiag
                    }
                }

                let byteVal = UInt8((min(1.0, max(0.0, intensity)) * 255.0).rounded())
                let idx = (py * size + px) * 4
                pixels[idx + 0] = byteVal
                pixels[idx + 1] = byteVal
                pixels[idx + 2] = byteVal
                pixels[idx + 3] = byteVal
            }
        }

        return makeTextureResource(fromRGBA: pixels, width: size, height: size)
    }

    private static func makeBackdropSphere(radius: Float, seed: UInt64) -> ModelEntity? {
        let stacks = 24
        let slices = 48
        var positions: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity((stacks + 1) * (slices + 1))
        uvs.reserveCapacity((stacks + 1) * (slices + 1))
        indices.reserveCapacity(stacks * slices * 12)

        for i in 0...stacks {
            let v = Float(i) / Float(stacks)
            let phi = v * .pi
            let y = cos(phi) * radius
            let rSlice = sin(phi) * radius
            for j in 0...slices {
                let u = Float(j) / Float(slices)
                let theta = u * 2.0 * .pi
                positions.append(SIMD3<Float>(rSlice * cos(theta), y, rSlice * sin(theta)))
                uvs.append(SIMD2<Float>(u, v))
            }
        }

        let stride = UInt32(slices + 1)
        for i in 0..<UInt32(stacks) {
            for j in 0..<UInt32(slices) {
                let r1 = i * stride + j
                let r2 = (i + 1) * stride + j
                indices.append(contentsOf: [
                    r1, r2, r1 + 1, r1 + 1, r2, r2 + 1,
                    r1, r1 + 1, r2, r1 + 1, r2 + 1, r2,
                ])
            }
        }

        var descriptor = MeshDescriptor(name: "DeepSpaceBackdrop")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        guard let mesh = try? MeshResource.generate(from: [descriptor]) else { return nil }

        var material = UnlitMaterial()
        if let milkyWayTex = makeMilkyWayBackdropTexture(width: 1024, height: 512, seed: seed) {
            material.color = .init(tint: .white, texture: .init(milkyWayTex))
        } else {
            material.color = .init(tint: UIColor(red: 0.005, green: 0.007, blue: 0.014, alpha: 1.0))
        }

        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = "DeepSpaceBackdrop"
        return entity
    }

    /// Generates a deterministic 1024x512 equirectangular Galactic Milky Way & nebula dust-rift texture.
    /// Uses seamless 3D unit-sphere coordinates so there are zero meridian seams or polar artifacts.
    private static func makeMilkyWayBackdropTexture(width: Int, height: Int, seed: UInt64) -> TextureResource? {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        let phase = Float(seed & 0xFFFF) * 0.00031

        var cosLon = [Float](repeating: 0.0, count: width)
        var sinLon = [Float](repeating: 0.0, count: width)
        var warp = [Float](repeating: 0.0, count: width)
        for px in 0..<width {
            let lon = ((Float(px) + 0.5) / Float(width)) * 2.0 * .pi
            cosLon[px] = cos(lon)
            sinLon[px] = sin(lon)
            warp[px] = 0.042 * sin(lon * 2.0 + phase) + 0.022 * cos(lon * 3.0 - 0.8)
        }

        let tealCenter = simd_normalize(SIMD3<Float>(-0.62, -0.09, -0.78))
        let indigoCenter = simd_normalize(SIMD3<Float>(0.76, 0.07, 0.64))
        let emberCenter = simd_normalize(SIMD3<Float>(0.34, -0.05, 0.94))

        for py in 0..<height {
            let phi = ((Float(py) + 0.5) / Float(height)) * .pi
            let ny = cos(phi)
            let sinPhi = sin(phi)
            let rowOffset = py * width * 4

            for px in 0..<width {
                let nx = sinPhi * cosLon[px]
                let nz = sinPhi * sinLon[px]
                let planeY = ny + warp[px]
                let planeY2 = planeY * planeY

                var r: Float = 0.004
                var g: Float = 0.006
                var b: Float = 0.012

                let haloBand = exp(-planeY2 * 7.5)
                if haloBand > 0.004 {
                    let coreBand = exp(-planeY2 * 34.0)
                    let fbm = sphericalCloudNoise(nx: nx, ny: ny, nz: nz, phase: phase)
                    let ridge = sphericalRiftNoise(nx: nx, ny: ny, nz: nz, phase: phase)

                    let armDensity = haloBand * (0.42 + 0.58 * fbm)
                    r += 0.046 * armDensity + 0.042 * coreBand * fbm
                    g += 0.058 * armDensity + 0.048 * coreBand * fbm
                    b += 0.088 * armDensity + 0.064 * coreBand * fbm

                    // Warm Galactic Core bulge toward +z.
                    let coreFacing = max(0.0, nz)
                    let coreBulge = coreFacing * coreFacing * exp(-planeY2 * 13.0) * (0.55 + 0.45 * fbm)
                    let coreNucleus = coreFacing * coreFacing * coreFacing * coreFacing * exp(-planeY2 * 30.0)
                    r += 0.22 * coreBulge + 0.14 * coreNucleus
                    g += 0.155 * coreBulge + 0.105 * coreNucleus
                    b += 0.095 * coreBulge + 0.068 * coreNucleus

                    // Faint localized deep-space teal, indigo, and dust-ember nebula wisps.
                    let dTeal = max(0.0, nx * tealCenter.x + ny * tealCenter.y + nz * tealCenter.z)
                    let tealWisp = dTeal * dTeal * dTeal * dTeal * fbm * haloBand
                    r += 0.016 * tealWisp; g += 0.068 * tealWisp; b += 0.086 * tealWisp

                    let dIndigo = max(0.0, nx * indigoCenter.x + ny * indigoCenter.y + nz * indigoCenter.z)
                    let indigoWisp = dIndigo * dIndigo * dIndigo * dIndigo * (0.4 + 0.6 * fbm) * haloBand
                    r += 0.042 * indigoWisp; g += 0.036 * indigoWisp; b += 0.094 * indigoWisp

                    let dEmber = max(0.0, nx * emberCenter.x + ny * emberCenter.y + nz * emberCenter.z)
                    let emberWisp = dEmber * dEmber * dEmber * dEmber * fbm * coreBand
                    r += 0.075 * emberWisp; g += 0.034 * emberWisp; b += 0.028 * emberWisp

                    // Dark interstellar dust-rift lanes carving absorption across the galactic equator.
                    let riftEnvelope = exp(-planeY2 * 52.0) * (0.55 + 0.45 * coreFacing)
                    let transmittance = max(0.14, 1.0 - min(0.86, max(0.0, ridge - 0.34) * 1.48 * riftEnvelope))
                    r = 0.004 + (r - 0.004) * transmittance
                    g = 0.006 + (g - 0.006) * transmittance
                    b = 0.012 + (b - 0.012) * transmittance

                    let speckle = fastPixelHash(x: px, y: py, seed: seed)
                    if speckle > 0.945 {
                        let gl = (speckle - 0.945) * 1.65 * coreBand * transmittance
                        r += gl * 0.92; g += gl * 0.95; b += gl
                    }
                }

                let idx = rowOffset + px * 4
                pixels[idx + 0] = UInt8((min(1.0, max(0.0, r)) * 255.0).rounded())
                pixels[idx + 1] = UInt8((min(1.0, max(0.0, g)) * 255.0).rounded())
                pixels[idx + 2] = UInt8((min(1.0, max(0.0, b)) * 255.0).rounded())
                pixels[idx + 3] = 255
            }
        }

        return makeTextureResource(fromRGBA: pixels, width: width, height: height)
    }

    private static func sphericalCloudNoise(nx: Float, ny: Float, nz: Float, phase: Float) -> Float {
        let o1 = sin(nx * 3.1 + phase) * cos(nz * 2.9 - 0.6) + cos(ny * 4.2 + nz * 2.4)
        let o2 = 0.55 * sin(nx * 7.4 - nz * 6.3 + 1.2) * cos(ny * 6.8 + nx * 3.5)
        let o3 = 0.28 * cos(nx * 14.5 + ny * 11.2 - nz * 13.8)
        return min(1.0, max(0.0, (o1 + o2 + o3) * 0.26 + 0.52))
    }

    private static func sphericalRiftNoise(nx: Float, ny: Float, nz: Float, phase: Float) -> Float {
        let w1 = sin(nx * 4.8 + nz * 3.7 + phase * 1.3) * cos(ny * 7.6 - nx * 2.9)
        let w2 = 0.52 * sin(nx * 11.3 - ny * 9.4 + nz * 8.2)
        let w3 = 0.25 * cos(nx * 21.0 + nz * 19.5 - ny * 14.0)
        return min(1.0, max(0.0, 1.0 - abs(w1 * 0.68 + w2 * 0.38 + w3 * 0.22)))
    }

    private static func fastPixelHash(x: Int, y: Int, seed: UInt64) -> Float {
        var h = UInt64(bitPattern: Int64(x &* 374_761_393 &+ y &* 668_265_263)) ^ seed
        h = (h ^ (h >> 13)) &* 1_274_126_177
        h ^= (h >> 16)
        return Float(h & 0xFFFF) / 65535.0
    }

    private static func makeTextureResource(fromRGBA pixels: [UInt8], width: Int, height: Int) -> TextureResource? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let cgImage = CGImage(
                  width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: width * 4, space: colorSpace, bitmapInfo: bitmapInfo,
                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
              ) else {
            return nil
        }
        return try? TextureResource(image: cgImage, options: .init(semantic: .color))
    }
}
