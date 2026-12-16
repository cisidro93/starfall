import Foundation
import RealityKit
import UIKit
import simd

/// Reusable procedural hard-surface mesh accumulator, cross-section rings,
/// PBR material definitions, nav beacons, and layered fusion engine plumes.
@MainActor
enum HullMeshPrimitives {

    struct HullStyle {
        let armorTint: UIColor
        let armorRoughness: Float
        let armorMetallic: Float
        let trimColor: UIColor
        let trimMetallic: Float
        let trimRoughness: Float
        let canopyTint: UIColor
        let emissiveTint: UIColor
        let plumeOuterColor: UIColor
        let plumeCoreColor: UIColor
        let plumeRadius: Float
        let plumeLength: Float
    }

    struct MaterialSet {
        let armor: PhysicallyBasedMaterial
        let frame: PhysicallyBasedMaterial
        let trim: PhysicallyBasedMaterial
        let canopy: PhysicallyBasedMaterial
        let glow: UnlitMaterial
    }

    static func styleForHull(_ hullID: String) -> HullStyle {
        switch hullID {
        case "sf2a_viper":
            return HullStyle(
                armorTint: UIColor(red: 0.44, green: 0.49, blue: 0.58, alpha: 1.0),
                armorRoughness: 0.32, armorMetallic: 0.86,
                trimColor: UIColor(red: 0.88, green: 0.31, blue: 0.20, alpha: 1.0),
                trimMetallic: 0.52, trimRoughness: 0.30,
                canopyTint: UIColor(red: 0.08, green: 0.14, blue: 0.22, alpha: 1.0),
                emissiveTint: UIColor(red: 0.92, green: 0.38, blue: 0.24, alpha: 1.0),
                plumeOuterColor: UIColor(red: 0.42, green: 0.78, blue: 1.00, alpha: 1.0),
                plumeCoreColor: UIColor(red: 0.92, green: 0.97, blue: 1.00, alpha: 1.0),
                plumeRadius: 0.34, plumeLength: 1.28
            )
        case "sf4c_cobra":
            return HullStyle(
                armorTint: UIColor(red: 0.52, green: 0.58, blue: 0.65, alpha: 1.0),
                armorRoughness: 0.36, armorMetallic: 0.82,
                trimColor: UIColor(red: 0.49, green: 0.61, blue: 0.71, alpha: 1.0),
                trimMetallic: 0.70, trimRoughness: 0.26,
                canopyTint: UIColor(red: 0.07, green: 0.15, blue: 0.23, alpha: 1.0),
                emissiveTint: UIColor(red: 0.68, green: 0.84, blue: 0.95, alpha: 1.0),
                plumeOuterColor: UIColor(red: 0.46, green: 0.76, blue: 0.94, alpha: 1.0),
                plumeCoreColor: UIColor(red: 0.92, green: 0.96, blue: 1.00, alpha: 1.0),
                plumeRadius: 0.40, plumeLength: 1.24
            )
        case "sf7t_atlas":
            return HullStyle(
                armorTint: UIColor(red: 0.58, green: 0.56, blue: 0.50, alpha: 1.0),
                armorRoughness: 0.46, armorMetallic: 0.76,
                trimColor: UIColor(red: 0.85, green: 0.64, blue: 0.29, alpha: 1.0),
                trimMetallic: 0.44, trimRoughness: 0.38,
                canopyTint: UIColor(red: 0.11, green: 0.16, blue: 0.21, alpha: 1.0),
                emissiveTint: UIColor(red: 0.92, green: 0.72, blue: 0.34, alpha: 1.0),
                plumeOuterColor: UIColor(red: 0.94, green: 0.68, blue: 0.32, alpha: 1.0),
                plumeCoreColor: UIColor(red: 1.00, green: 0.95, blue: 0.84, alpha: 1.0),
                plumeRadius: 0.48, plumeLength: 1.32
            )
        case "sf9x_astrolabe":
            return HullStyle(
                armorTint: UIColor(red: 0.38, green: 0.43, blue: 0.51, alpha: 1.0),
                armorRoughness: 0.30, armorMetallic: 0.88,
                trimColor: UIColor(red: 0.86, green: 0.69, blue: 0.34, alpha: 1.0),
                trimMetallic: 0.82, trimRoughness: 0.24,
                canopyTint: UIColor(red: 0.06, green: 0.13, blue: 0.21, alpha: 1.0),
                emissiveTint: UIColor(red: 0.82, green: 0.90, blue: 0.98, alpha: 1.0),
                plumeOuterColor: UIColor(red: 0.48, green: 0.80, blue: 1.00, alpha: 1.0),
                plumeCoreColor: UIColor(red: 0.95, green: 0.98, blue: 1.00, alpha: 1.0),
                plumeRadius: 0.46, plumeLength: 1.42
            )
        default:
            return HullStyle(
                armorTint: UIColor(red: 0.54, green: 0.59, blue: 0.66, alpha: 1.0),
                armorRoughness: 0.34, armorMetallic: 0.84,
                trimColor: UIColor(red: 0.85, green: 0.64, blue: 0.29, alpha: 1.0),
                trimMetallic: 0.62, trimRoughness: 0.28,
                canopyTint: UIColor(red: 0.07, green: 0.16, blue: 0.25, alpha: 1.0),
                emissiveTint: UIColor(red: 0.78, green: 0.89, blue: 0.97, alpha: 1.0),
                plumeOuterColor: UIColor(red: 0.45, green: 0.79, blue: 0.98, alpha: 1.0),
                plumeCoreColor: UIColor(red: 0.92, green: 0.97, blue: 1.00, alpha: 1.0),
                plumeRadius: 0.35, plumeLength: 1.22
            )
        }
    }

    static func makeMaterials(for style: HullStyle) -> MaterialSet {
        var armor = PhysicallyBasedMaterial()
        if let tex = SolSceneBuilder.loadAssetTexture("tex_ship_hull_plating") {
            armor.baseColor = .init(tint: style.armorTint, texture: .init(tex))
        } else {
            armor.baseColor = .init(tint: style.armorTint)
        }
        armor.metallic = .init(floatLiteral: style.armorMetallic)
        armor.roughness = .init(floatLiteral: style.armorRoughness)
        armor.specular = .init(floatLiteral: 0.62)

        var frame = PhysicallyBasedMaterial()
        frame.baseColor = .init(tint: UIColor(red: 0.11, green: 0.13, blue: 0.16, alpha: 1.0))
        frame.metallic = .init(floatLiteral: 0.90)
        frame.roughness = .init(floatLiteral: 0.48)

        var trim = PhysicallyBasedMaterial()
        trim.baseColor = .init(tint: style.trimColor)
        trim.metallic = .init(floatLiteral: style.trimMetallic)
        trim.roughness = .init(floatLiteral: style.trimRoughness)

        var canopy = PhysicallyBasedMaterial()
        canopy.baseColor = .init(tint: style.canopyTint)
        canopy.metallic = .init(floatLiteral: 0.14)
        canopy.roughness = .init(floatLiteral: 0.07)
        canopy.clearcoat = .init(floatLiteral: 0.96)
        canopy.clearcoatRoughness = .init(floatLiteral: 0.05)
        canopy.blending = .transparent(opacity: .init(floatLiteral: 0.86))

        let glow = UnlitMaterial(color: style.emissiveTint)
        return MaterialSet(armor: armor, frame: frame, trim: trim, canopy: canopy, glow: glow)
    }

    // MARK: - Shared Assemblies

    static func addTwinEngineBells(
        x: Float, y: Float, zStart: Float, zBellEnd: Float,
        shroudRadius: Float, bellRadius: Float,
        armor: inout HullMeshAccumulator,
        frame: inout HullMeshAccumulator,
        glow: inout HullMeshAccumulator
    ) {
        let zMid = zBellEnd - 0.52
        for side: Float in [-1.0, 1.0] {
            let ex = side * x
            armor.addTube(
                from: SIMD3<Float>(ex, y, zStart), to: SIMD3<Float>(ex, y, zMid),
                rStart: shroudRadius * 1.04, rEnd: shroudRadius, sides: 10
            )
            frame.addTube(
                from: SIMD3<Float>(ex, y, zMid - 0.04), to: SIMD3<Float>(ex, y, zBellEnd),
                rStart: bellRadius * 0.82, rEnd: bellRadius, sides: 12
            )
            glow.addTube(
                from: SIMD3<Float>(ex, y, zBellEnd - 0.14), to: SIMD3<Float>(ex, y, zBellEnd - 0.02),
                rStart: bellRadius * 0.68, rEnd: bellRadius * 0.74, sides: 10
            )
        }
    }

    static func attachNavBeacons(anchor: SIMD3<Float>, to parent: Entity) {
        let beaconMesh = MeshResource.generateSphere(radius: 0.085)
        let portMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.31, blue: 0.20, alpha: 1.0))
        let stbdMat = UnlitMaterial(color: UIColor(red: 0.37, green: 0.73, blue: 0.54, alpha: 1.0))

        let port = ModelEntity(mesh: beaconMesh, materials: [portMat])
        port.name = "NavBeacon_Port"
        port.position = SIMD3<Float>(-anchor.x, anchor.y, anchor.z)
        parent.addChild(port)

        let stbd = ModelEntity(mesh: beaconMesh, materials: [stbdMat])
        stbd.name = "NavBeacon_Starboard"
        stbd.position = SIMD3<Float>(anchor.x, anchor.y, anchor.z)
        parent.addChild(stbd)
    }

    static func attachEnginePlumes(
        anchor: SIMD3<Float>,
        style: HullStyle,
        to parent: Entity
    ) -> (ModelEntity, ModelEntity) {
        let outerMesh = makePlumeConeMesh(
            name: "PlumeOuter", radius: style.plumeRadius, length: style.plumeLength, sides: 12
        )
        let coreMesh = makePlumeConeMesh(
            name: "PlumeInnerCore",
            radius: style.plumeRadius * 0.48,
            length: style.plumeLength * 0.72,
            sides: 10
        )

        var outerMat = UnlitMaterial(color: style.plumeOuterColor)
        outerMat.blending = .transparent(opacity: .init(floatLiteral: 0.44))

        var coreMat = UnlitMaterial(color: style.plumeCoreColor)
        coreMat.blending = .transparent(opacity: .init(floatLiteral: 0.92))

        let fallback = MeshResource.generateSphere(radius: style.plumeRadius)

        func makeSide(name: String, sign: Float) -> ModelEntity {
            let outer = ModelEntity(mesh: outerMesh ?? fallback, materials: [outerMat])
            outer.name = name
            outer.position = SIMD3<Float>(sign * anchor.x, anchor.y, anchor.z - 0.04)
            let core = ModelEntity(mesh: coreMesh ?? fallback, materials: [coreMat])
            core.name = "\(name)_Core"
            outer.addChild(core)
            parent.addChild(outer)
            return outer
        }

        return (makeSide(name: "LeftPlume", sign: -1.0), makeSide(name: "RightPlume", sign: 1.0))
    }

    /// Tapered fusion exhaust envelope anchored at z = 0 extending aft along +Z so
    /// SpaceSceneView's dynamic Z-scale stretches cleanly behind the engine bell.
    private static func makePlumeConeMesh(
        name: String, radius: Float, length: Float, sides: Int
    ) -> MeshResource? {
        var acc = HullMeshAccumulator(name: name)
        let stations: [(Float, Float)] = [
            (0.00, radius * 0.86),
            (length * 0.16, radius * 1.04),
            (length * 0.52, radius * 0.62),
            (length * 1.00, 0.015),
        ]
        let rings = stations.map { (z, r) -> [SIMD3<Float>] in
            (0..<sides).map { i in
                let theta = (Float(i) / Float(sides)) * 2.0 * .pi
                return SIMD3<Float>(cos(theta) * r, sin(theta) * r, z)
            }
        }
        acc.addLoft(rings: rings, closedCaps: true, uvScale: 1.0)
        return acc.build()
    }

    static func attachMesh(_ accumulator: HullMeshAccumulator, material: any Material, to parent: Entity) {
        guard let mesh = accumulator.build() else { return }
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = accumulator.name
        parent.addChild(entity)
    }

    // MARK: - Cross-Section Ring Helpers (CCW looking toward -Z)

    static func octRing(
        z: Float, y: Float, rx: Float, ryTop: Float, ryBot: Float,
        topFlat: Float, xOffset: Float = 0.0
    ) -> [SIMD3<Float>] {
        let tx = rx * topFlat
        let sideUp = y + ryTop * 0.34
        let sideDn = y - ryBot * 0.34
        return [
            SIMD3<Float>(xOffset + rx, sideDn, z),
            SIMD3<Float>(xOffset + rx, sideUp, z),
            SIMD3<Float>(xOffset + tx, y + ryTop, z),
            SIMD3<Float>(xOffset - tx, y + ryTop, z),
            SIMD3<Float>(xOffset - rx, sideUp, z),
            SIMD3<Float>(xOffset - rx, sideDn, z),
            SIMD3<Float>(xOffset - tx, y - ryBot, z),
            SIMD3<Float>(xOffset + tx, y - ryBot, z),
        ]
    }

    static func hexWingRing(
        x: Float, y: Float, zFront: Float, zBack: Float, thick: Float
    ) -> [SIMD3<Float>] {
        let midF = zFront + (zBack - zFront) * 0.24
        let midB = zFront + (zBack - zFront) * 0.78
        let halfT = thick * 0.5
        return [
            SIMD3<Float>(x, y, zFront),
            SIMD3<Float>(x, y + halfT, midF),
            SIMD3<Float>(x, y + halfT * 0.85, midB),
            SIMD3<Float>(x, y, zBack),
            SIMD3<Float>(x, y - halfT * 0.85, midB),
            SIMD3<Float>(x, y - halfT, midF),
        ]
    }

    static func boxRing(center: SIMD3<Float>, size: SIMD2<Float>) -> [SIMD3<Float>] {
        let hx = size.x * 0.5
        let hy = size.y * 0.5
        return [
            SIMD3<Float>(center.x + hx, center.y - hy, center.z),
            SIMD3<Float>(center.x + hx, center.y + hy, center.z),
            SIMD3<Float>(center.x - hx, center.y + hy, center.z),
            SIMD3<Float>(center.x - hx, center.y - hy, center.z),
        ]
    }
}

// MARK: - Faceted Outward-Wound Procedural Mesh Accumulator

@MainActor
struct HullMeshAccumulator {
    let name: String
    private var positions: [SIMD3<Float>] = []
    private var normals: [SIMD3<Float>] = []
    private var uvs: [SIMD2<Float>] = []
    private var indices: [UInt32] = []

    init(name: String) {
        self.name = name
    }

    mutating func addTri(
        _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, uvScale: Float = 0.28
    ) {
        let raw = simd_cross(b - a, c - a)
        let len = simd_length(raw)
        guard len > 1e-6 else { return }
        let n = raw / len
        let base = UInt32(positions.count)
        positions.append(contentsOf: [a, b, c])
        normals.append(contentsOf: [n, n, n])
        uvs.append(contentsOf: [
            projectUV(a, n, uvScale), projectUV(b, n, uvScale), projectUV(c, n, uvScale)
        ])
        indices.append(contentsOf: [base, base + 1, base + 2])
    }

    mutating func addQuad(
        _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>,
        uvScale: Float = 0.28
    ) {
        addTri(a, b, c, uvScale: uvScale)
        addTri(a, c, d, uvScale: uvScale)
    }

    mutating func addLoft(rings: [[SIMD3<Float>]], closedCaps: Bool = true, uvScale: Float = 0.28) {
        guard rings.count >= 2, let count = rings.first?.count, count >= 3 else { return }
        for r in 0..<(rings.count - 1) {
            let r0 = rings[r]
            let r1 = rings[r + 1]
            for i in 0..<count {
                let j = (i + 1) % count
                addQuad(r0[i], r0[j], r1[j], r1[i], uvScale: uvScale)
            }
        }
        guard closedCaps else { return }
        if let first = rings.first {
            let center = first.reduce(SIMD3<Float>.zero, +) / Float(count)
            for i in 0..<count { addTri(center, first[(i + 1) % count], first[i], uvScale: uvScale) }
        }
        if let last = rings.last {
            let center = last.reduce(SIMD3<Float>.zero, +) / Float(count)
            for i in 0..<count { addTri(center, last[i], last[(i + 1) % count], uvScale: uvScale) }
        }
    }

    mutating func addMirroredLoft(rings: [[SIMD3<Float>]], uvScale: Float = 0.28) {
        addLoft(rings: rings, closedCaps: true, uvScale: uvScale)
        let mirrored = rings.map { ring in
            ring.reversed().map { SIMD3<Float>(-$0.x, $0.y, $0.z) }
        }
        addLoft(rings: mirrored, closedCaps: true, uvScale: uvScale)
    }

    mutating func addTube(
        from: SIMD3<Float>, to: SIMD3<Float>, rStart: Float, rEnd: Float,
        sides: Int = 10, uvScale: Float = 0.32
    ) {
        let axis = to - from
        let length = simd_length(axis)
        guard length > 1e-5 else { return }
        let dir = axis / length
        let refUp: SIMD3<Float> = abs(dir.y) > 0.92 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(refUp, dir))
        let up = simd_cross(dir, right)

        let ringA = (0..<sides).map { i -> SIMD3<Float> in
            let t = (Float(i) / Float(sides)) * 2.0 * .pi
            return from + (right * cos(t) + up * sin(t)) * rStart
        }
        let ringB = (0..<sides).map { i -> SIMD3<Float> in
            let t = (Float(i) / Float(sides)) * 2.0 * .pi
            return to + (right * cos(t) + up * sin(t)) * rEnd
        }
        addLoft(rings: [ringA, ringB], closedCaps: true, uvScale: uvScale)
    }

    mutating func addStrut(
        from: SIMD3<Float>, to: SIMD3<Float>, width: Float, depth: Float, uvScale: Float = 0.65
    ) {
        let axis = to - from
        let length = simd_length(axis)
        guard length > 1e-5 else { return }
        let dir = axis / length
        let refUp: SIMD3<Float> = abs(dir.y) > 0.92 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(refUp, dir))
        let up = simd_cross(dir, right)
        let hw = width * 0.5
        let hd = depth * 0.5

        func ring(at p: SIMD3<Float>) -> [SIMD3<Float>] {
            [
                p + right * hw - up * hd,
                p + right * hw + up * hd,
                p - right * hw + up * hd,
                p - right * hw - up * hd,
            ]
        }
        addLoft(rings: [ring(at: from), ring(at: to)], closedCaps: true, uvScale: uvScale)
    }

    mutating func addBox(
        center: SIMD3<Float>,
        size: SIMD3<Float>,
        rotation: simd_quatf = simd_quatf(ix: 0, iy: 0, iz: 0, r: 1),
        uvScale: Float = 0.35
    ) {
        let h = size * 0.5
        func pt(_ sx: Float, _ sy: Float, _ sz: Float) -> SIMD3<Float> {
            center + rotation.act(SIMD3<Float>(sx * h.x, sy * h.y, sz * h.z))
        }
        let fbl = pt(-1, -1, -1), fbr = pt(1, -1, -1), ftr = pt(1, 1, -1), ftl = pt(-1, 1, -1)
        let bbl = pt(-1, -1, 1), bbr = pt(1, -1, 1), btr = pt(1, 1, 1), btl = pt(-1, 1, 1)
        addQuad(fbr, fbl, ftl, ftr, uvScale: uvScale)
        addQuad(bbl, bbr, btr, btl, uvScale: uvScale)
        addQuad(fbl, bbl, btl, ftl, uvScale: uvScale)
        addQuad(bbr, fbr, ftr, btr, uvScale: uvScale)
        addQuad(ftl, btl, btr, ftr, uvScale: uvScale)
        addQuad(bbl, fbl, fbr, bbr, uvScale: uvScale)
    }

    func build() -> MeshResource? {
        guard !indices.isEmpty else { return nil }
        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
    }

    private func projectUV(_ p: SIMD3<Float>, _ n: SIMD3<Float>, _ scale: Float) -> SIMD2<Float> {
        let ax = abs(n.x), ay = abs(n.y), az = abs(n.z)
        if ay >= ax && ay >= az { return SIMD2<Float>(p.x * scale, p.z * scale) }
        if ax >= az { return SIMD2<Float>(p.z * scale, p.y * scale) }
        return SIMD2<Float>(p.x * scale, p.y * scale)
    }
}
