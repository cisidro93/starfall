import Foundation
import RealityKit

/// Assembles player spacecraft entities from procedural hard-sci-fi hull silhouettes
/// (`ShipHullMeshes`) and armored Naval Titanium cockpit interiors (`CockpitInteriorBuilder`).
@MainActor
enum ShipEntityBuilder {

    struct BuiltShip {
        let hullID: String
        let root: Entity
        let exteriorRoot: Entity
        let cockpitInteriorRoot: Entity
        let leftPlume: ModelEntity
        let rightPlume: ModelEntity
    }

    static func makeKestrelShip() -> BuiltShip {
        makeShip(hullID: "sf1v_kestrel")
    }

    static func makeShip(hullID: String) -> BuiltShip {
        let root = Entity()
        root.name = "PlayerShip_\(hullID)"

        let exterior = ShipHullMeshes.buildExterior(hullID: hullID)
        root.addChild(exterior.root)

        let cockpitInterior = CockpitInteriorBuilder.makeCockpitInterior(hullID: hullID)
        root.addChild(cockpitInterior)

        return BuiltShip(
            hullID: hullID,
            root: root,
            exteriorRoot: exterior.root,
            cockpitInteriorRoot: cockpitInterior,
            leftPlume: exterior.leftPlume,
            rightPlume: exterior.rightPlume
        )
    }
}
