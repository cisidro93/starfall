import Foundation

/// Acoustic propulsion signature for a specific playable starship hull.
/// Tunes rate, cabin/exterior balance, and boost punch so each ship feels distinct.
struct HullAudioProfile: Sendable, Equatable {
    let hullID: String
    let baseThrusterRate: Float
    let maxThrusterRate: Float
    let boostRate: Float
    let cabinGain: Float
    let thrusterGain: Float
    let boostRateMultiplier: Float
    let chaseExteriorBoost: Float

    static func profile(for hullID: String) -> HullAudioProfile {
        switch hullID {
        case "sf2a_viper":
            return HullAudioProfile(
                hullID: hullID,
                baseThrusterRate: 0.78,
                maxThrusterRate: 1.74,
                boostRate: 2.00,
                cabinGain: 0.30,
                thrusterGain: 0.58,
                boostRateMultiplier: 1.08,
                chaseExteriorBoost: 1.28
            )
        case "sf4c_cobra":
            return HullAudioProfile(
                hullID: hullID,
                baseThrusterRate: 0.62,
                maxThrusterRate: 1.48,
                boostRate: 1.76,
                cabinGain: 0.38,
                thrusterGain: 0.48,
                boostRateMultiplier: 0.96,
                chaseExteriorBoost: 1.22
            )
        case "sf7t_atlas":
            return HullAudioProfile(
                hullID: hullID,
                baseThrusterRate: 0.50,
                maxThrusterRate: 1.22,
                boostRate: 1.46,
                cabinGain: 0.44,
                thrusterGain: 0.44,
                boostRateMultiplier: 0.84,
                chaseExteriorBoost: 1.18
            )
        case "sf9x_astrolabe":
            return HullAudioProfile(
                hullID: hullID,
                baseThrusterRate: 0.54,
                maxThrusterRate: 1.36,
                boostRate: 1.64,
                cabinGain: 0.42,
                thrusterGain: 0.54,
                boostRateMultiplier: 0.90,
                chaseExteriorBoost: 1.24
            )
        default: // sf1v_kestrel
            return HullAudioProfile(
                hullID: "sf1v_kestrel",
                baseThrusterRate: 0.68,
                maxThrusterRate: 1.56,
                boostRate: 1.88,
                cabinGain: 0.36,
                thrusterGain: 0.50,
                boostRateMultiplier: 1.00,
                chaseExteriorBoost: 1.24
            )
        }
    }
}

/// Persistent 6-bus audio mix configuration stored in UserDefaults.
struct AudioMixSettings: Codable, Sendable, Equatable {
    var masterVolume: Float = 0.88
    var sfxVolume: Float = 0.90
    var ambienceVolume: Float = 0.72
    var musicVolume: Float = 0.48
    var uiVolume: Float = 0.75
    var commsVolume: Float = 0.80
    var covasEnabled: Bool = true
    var isMuted: Bool = false

    private static let defaultsKey = "starfall_audio_mix_v1"

    static func load() -> AudioMixSettings {
        guard let raw = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(AudioMixSettings.self, from: raw) else {
            return AudioMixSettings()
        }
        return decoded
    }

    func save() {
        if let encoded = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(encoded, forKey: Self.defaultsKey)
        }
    }

    var effectiveMaster: Float {
        isMuted ? 0.0 : max(0.0, min(1.0, masterVolume))
    }

    var effectiveSFX: Float {
        effectiveMaster * max(0.0, min(1.0, sfxVolume))
    }

    var effectiveAmbience: Float {
        effectiveMaster * max(0.0, min(1.0, ambienceVolume))
    }

    var effectiveMusic: Float {
        effectiveMaster * max(0.0, min(1.0, musicVolume))
    }

    var effectiveUI: Float {
        effectiveMaster * max(0.0, min(1.0, uiVolume))
    }

    var effectiveComms: Float {
        effectiveMaster * max(0.0, min(1.0, commsVolume))
    }
}
