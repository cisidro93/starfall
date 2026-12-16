import Foundation
import RealityKit
import UIKit
import CoreGraphics
import simd

@MainActor
enum ProceduralSpaceTextures {

    private static var cachedPhotosphere: TextureResource?
    private static var cachedInnerCorona: TextureResource?
    private static var cachedOuterCorona: TextureResource?
    private static var cachedPlanetaryRing: TextureResource?
    private static var cachedTerranClouds: TextureResource?
    private static var cachedFallbackEarth: TextureResource?

    /// Cached 512x256 seamless equirectangular solar photosphere granulation texture
    /// (bright convection cells, darker intergranular lanes, and subtle active filaments).
    static func solarPhotosphereTexture() -> TextureResource? {
        if let cached = cachedPhotosphere { return cached }
        let width = 512
        let height = 256
        var pixels = [UInt8](repeating: 255, count: width * height * 4)

        var cosLon = [Float](repeating: 0, count: width)
        var sinLon = [Float](repeating: 0, count: width)
        for px in 0..<width {
            let lon = ((Float(px) + 0.5) / Float(width)) * 2.0 * .pi
            cosLon[px] = cos(lon)
            sinLon[px] = sin(lon)
        }

        for py in 0..<height {
            let phi = ((Float(py) + 0.5) / Float(height)) * .pi
            let ny = cos(phi)
            let sinPhi = sin(phi)
            let rowOffset = py * width * 4

            for px in 0..<width {
                let nx = sinPhi * cosLon[px]
                let nz = sinPhi * sinLon[px]

                // Supergranulation + boiling convection cell network on the 3D sphere.
                let macro = sin(nx * 5.2 + nz * 4.1) * cos(ny * 5.8 - nx * 3.4)
                let cellA = abs(sin(nx * 14.5 + ny * 11.2) * cos(nz * 13.8 - ny * 9.6))
                let cellB = abs(cos(nx * 26.0 - nz * 23.0 + macro * 1.4) * sin(ny * 25.0 + nx * 19.0))
                let micro = sin(nx * 44.0 + nz * 39.0) * cos(ny * 41.0 - nz * 33.0)

                let granules = (1.0 - cellA) * 0.52 + (1.0 - cellB) * 0.34 + micro * 0.08
                let plage = max(0.0, macro) * 0.14
                // Bright convective core + slight limb-brightening warmth so tinting reads vividly.
                let lum = min(1.0, max(0.58, 0.64 + granules * 0.38 + plage))

                let idx = rowOffset + px * 4
                pixels[idx + 0] = UInt8((min(1.0, lum * 1.03) * 255.0).rounded())
                pixels[idx + 1] = UInt8((min(1.0, lum * 0.98) * 255.0).rounded())
                pixels[idx + 2] = UInt8((min(1.0, lum * 0.90) * 255.0).rounded())
                pixels[idx + 3] = 255
            }
        }

        let tex = makeTextureResource(fromRGBA: pixels, width: width, height: height)
        cachedPhotosphere = tex
        return tex
    }

    /// Cached 256x256 radial-falloff solar corona texture (inner chromosphere bloom or outer streamers).
    static func coronaGlowTexture(isInner: Bool) -> TextureResource? {
        if isInner, let cached = cachedInnerCorona { return cached }
        if !isInner, let cached = cachedOuterCorona { return cached }

        let size = 256
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let half = Float(size) * 0.5

        for py in 0..<size {
            let dy = (Float(py) + 0.5 - half) / half
            let dy2 = dy * dy
            let rowOffset = py * size * 4

            for px in 0..<size {
                let dx = (Float(px) + 0.5 - half) / half
                let r2 = dx * dx + dy2
                let r = sqrt(r2)

                var intensity: Float = 0.0
                if r < 1.0 {
                    let edgeFade = max(0.0, 1.0 - r)
                    let angle = atan2(dy, dx)
                    if isInner {
                        let radial = exp(-r2 * 5.0) * edgeFade * edgeFade
                        let limbWave = 1.0 + 0.12 * sin(angle * 7.0 + r * 4.5) + 0.08 * cos(angle * 13.0 - r * 3.0)
                        intensity = radial * limbWave
                    } else {
                        let radial = exp(-r2 * 3.6) * edgeFade * edgeFade * sqrt(edgeFade)
                        let s6 = pow(0.5 + 0.5 * cos(angle * 6.0 + 0.35), 3.0)
                        let s10 = pow(0.5 + 0.5 * cos(angle * 10.0 - 0.85), 4.0)
                        let streamers = 0.72 + 0.28 * s6 + 0.16 * s10
                        intensity = radial * streamers
                    }
                }

                let clamped = min(1.0, max(0.0, intensity))
                let byteVal = UInt8((clamped * 255.0).rounded())
                let idx = rowOffset + px * 4
                pixels[idx + 0] = byteVal
                pixels[idx + 1] = byteVal
                pixels[idx + 2] = byteVal
                pixels[idx + 3] = byteVal
            }
        }

        let tex = makeTextureResource(fromRGBA: pixels, width: size, height: size)
        if isInner {
            cachedInnerCorona = tex
        } else {
            cachedOuterCorona = tex
        }
        return tex
    }

    /// Cached 512x64 multi-band planetary ice/dust ring texture indexed radially along U
    /// with Cassini-style & Encke-style divisions, fine ringlets, and smooth feathered edges.
    static func planetaryRingTexture() -> TextureResource? {
        if let cached = cachedPlanetaryRing { return cached }
        let width = 512
        let height = 64
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        var radialAlpha = [Float](repeating: 0, count: width)
        var radialR = [Float](repeating: 0, count: width)
        var radialG = [Float](repeating: 0, count: width)
        var radialB = [Float](repeating: 0, count: width)

        for px in 0..<width {
            let u = (Float(px) + 0.5) / Float(width)
            let innerFade = smoothstep(edge0: 0.015, edge1: 0.06, x: u)
            let outerFade = 1.0 - smoothstep(edge0: 0.94, edge1: 0.99, x: u)

            let ringlets = 0.74
                + 0.14 * sin(u * 135.0)
                + 0.08 * cos(u * 290.0 + 0.7)
                + 0.04 * sin(u * 520.0)

            var density: Float = 0.0
            var tintR: Float = 0.86
            var tintG: Float = 0.82
            var tintB: Float = 0.76

            if u < 0.22 {
                // Inner translucent dusty crepe C-ring.
                let ramp = smoothstep(edge0: 0.04, edge1: 0.21, x: u)
                density = (0.14 + 0.16 * ramp) * ringlets
                tintR = 0.66; tintG = 0.65; tintB = 0.68
            } else if u < 0.58 {
                // Dense luminous multi-ringlet B-ring.
                let peak = 0.78 + 0.22 * sin((u - 0.22) / 0.36 * .pi)
                density = 0.88 * peak * ringlets
                tintR = 0.96; tintG = 0.92; tintB = 0.84
            } else if u < 0.66 {
                // Cassini-style primary orbital resonance gap.
                let leftDrop = 1.0 - smoothstep(edge0: 0.58, edge1: 0.598, x: u)
                let rightRise = smoothstep(edge0: 0.642, edge1: 0.66, x: u)
                density = max(0.02, (leftDrop * 0.55 + rightRise * 0.45) * ringlets)
                tintR = 0.68; tintG = 0.70; tintB = 0.76
            } else if u < 0.935 {
                // Outer A-ring with narrow Encke-style gap around u = 0.855.
                let enckeDip = 1.0 - 0.92 * exp(-pow((u - 0.856) / 0.011, 2.0))
                density = 0.64 * enckeDip * ringlets
                tintR = 0.86; tintG = 0.85; tintB = 0.82
            } else {
                // Thin outer shepherd F-ring filament.
                let fFilament = exp(-pow((u - 0.962) / 0.009, 2.0))
                density = 0.42 * fFilament
                tintR = 0.92; tintG = 0.94; tintB = 0.98
            }

            let alpha = min(0.96, max(0.0, density * innerFade * outerFade))
            radialAlpha[px] = alpha
            radialR[px] = tintR
            radialG[px] = tintG
            radialB[px] = tintB
        }

        for py in 0..<height {
            let v = (Float(py) + 0.5) / Float(height)
            let azWave = 0.95 + 0.05 * cos(v * 2.0 * .pi * 4.0)
            let rowOffset = py * width * 4

            for px in 0..<width {
                let a = min(1.0, max(0.0, radialAlpha[px] * azWave))
                let idx = rowOffset + px * 4
                pixels[idx + 0] = UInt8((radialR[px] * a * 255.0).rounded())
                pixels[idx + 1] = UInt8((radialG[px] * a * 255.0).rounded())
                pixels[idx + 2] = UInt8((radialB[px] * a * 255.0).rounded())
                pixels[idx + 3] = UInt8((a * 255.0).rounded())
            }
        }

        let tex = makeTextureResource(fromRGBA: pixels, width: width, height: height)
        cachedPlanetaryRing = tex
        return tex
    }

    /// Cached 512x256 seamless wispy cloud-deck texture with alpha for terran and ocean worlds.
    static func terranCloudTexture() -> TextureResource? {
        if let cached = cachedTerranClouds { return cached }
        let width = 512
        let height = 256
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        var cosLon = [Float](repeating: 0, count: width)
        var sinLon = [Float](repeating: 0, count: width)
        for px in 0..<width {
            let lon = ((Float(px) + 0.5) / Float(width)) * 2.0 * .pi
            cosLon[px] = cos(lon)
            sinLon[px] = sin(lon)
        }

        for py in 0..<height {
            let phi = ((Float(py) + 0.5) / Float(height)) * .pi
            let ny = cos(phi)
            let sinPhi = sin(phi)
            let shear = sin(ny * 4.2) * 0.55
            let rowOffset = py * width * 4

            for px in 0..<width {
                let nx = sinPhi * cosLon[px]
                let nz = sinPhi * sinLon[px]

                let w1 = sin(nx * 3.4 + shear + nz * 2.6) * cos(ny * 5.2 - nx * 2.1)
                let w2 = 0.55 * cos(nx * 8.2 - nz * 7.4 + shear * 1.6) * sin(ny * 8.8 + nz * 4.3)
                let w3 = 0.28 * sin(nx * 16.5 + ny * 13.0 - nz * 15.2)
                let combined = (w1 + w2 + w3) * 0.34 + 0.44

                let alpha = smoothstep(edge0: 0.48, edge1: 0.86, x: combined) * 0.84
                let idx = rowOffset + px * 4
                pixels[idx + 0] = UInt8((0.95 * alpha * 255.0).rounded())
                pixels[idx + 1] = UInt8((0.97 * alpha * 255.0).rounded())
                pixels[idx + 2] = UInt8((1.00 * alpha * 255.0).rounded())
                pixels[idx + 3] = UInt8((alpha * 255.0).rounded())
            }
        }

        let tex = makeTextureResource(fromRGBA: pixels, width: width, height: height)
        cachedTerranClouds = tex
        return tex
    }

    /// Fallback procedural Earth surface texture if the bundled asset texture is unavailable.
    static func proceduralEarthTexture(width: Int = 256, height: Int = 128) -> TextureResource? {
        if let cached = cachedFallbackEarth { return cached }
        var pixels = [UInt8](repeating: 255, count: width * height * 4)

        for py in 0..<height {
            let v = Double(py) / Double(height - 1)
            let lat = (0.5 - v) * .pi
            let cosLat = cos(lat)
            let sinLat = sin(lat)
            let absLat = abs(lat)

            for px in 0..<width {
                let lon = (Double(px) / Double(width)) * 2.0 * .pi
                let nx = cosLat * cos(lon)
                let ny = sinLat
                let nz = cosLat * sin(lon)

                let n1 = sin(nx * 2.6 + 0.4) * cos(ny * 2.9 - 0.3) + cos(nz * 2.4 + 1.1)
                let n2 = 0.5 * sin(nx * 6.2 - nz * 4.8) * cos(ny * 5.5 + 0.7)
                let n3 = 0.25 * cos(nx * 13.0 + ny * 11.0 - nz * 9.0)
                let elevation = (n1 + n2 + n3) * 0.45

                let r: Double
                let g: Double
                let b: Double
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

                let idx = (py * width + px) * 4
                pixels[idx + 0] = UInt8((r * 255.0).rounded())
                pixels[idx + 1] = UInt8((g * 255.0).rounded())
                pixels[idx + 2] = UInt8((b * 255.0).rounded())
                pixels[idx + 3] = 255
            }
        }

        let tex = makeTextureResource(fromRGBA: pixels, width: width, height: height)
        cachedFallbackEarth = tex
        return tex
    }

    private static func smoothstep(edge0: Float, edge1: Float, x: Float) -> Float {
        let t = min(1.0, max(0.0, (x - edge0) / max(0.0001, edge1 - edge0)))
        return t * t * (3.0 - 2.0 * t)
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
