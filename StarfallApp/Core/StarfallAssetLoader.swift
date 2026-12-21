import Foundation
import RealityKit

/// Cached `@MainActor` loader for Starfall's Blender-authored `.usdz` hero assets.
/// Loads each `.usdz` template once from the main app bundle and hands back cheap
/// `.clone(recursive: true)` instances so repeated asteroids, canisters, drones,
/// and ships stay locked at 60 fps on iPad. Returns `nil` if an asset is unavailable
/// so callers seamlessly fall back to their procedural meshes.
@MainActor
enum StarfallAssetLoader {

    private static var templateCache: [String: Entity] = [:]
    private static var missingNames: Set<String> = []

    static func clone(named name: String) -> Entity? {
        if let cached = templateCache[name] {
            return cached.clone(recursive: true)
        }
        guard !missingNames.contains(name) else {
            return nil
        }

        let url = Bundle.main.url(forResource: name, withExtension: "usdz")
            ?? Bundle.main.url(forResource: name, withExtension: "usdz", subdirectory: "Models")

        guard let assetURL = url else {
            missingNames.insert(name)
            return nil
        }

        do {
            let loaded = try Entity.load(contentsOf: assetURL)
            loaded.name = "USDZ_\(name)"
            templateCache[name] = loaded
            return loaded.clone(recursive: true)
        } catch {
            missingNames.insert(name)
            return nil
        }
    }

    static func preload(_ names: [String]) {
        for name in names {
            _ = clone(named: name)
        }
    }

    static func clearCache() {
        templateCache.removeAll()
        missingNames.removeAll()
    }
}
