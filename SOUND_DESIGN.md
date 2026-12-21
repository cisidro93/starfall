# Starfall Sound Design Bible (`SOUND_DESIGN.md`)

**North Star:** *The Expanse* books × *Elite Dangerous* — tactile hard-sci-fi aerospace instrumentation, weighty mechanical physicality, and vast atmospheric restraint. Never arcade bleeps, never cluttered constant noise.

---

## 1. Mix Architecture & Loudness Targets

- **Loudness Target:** `-16 LUFS` integrated on iPad stereo speakers / headphones, `-1.0 dBTP` ceiling.
- **Format:** 44.1 kHz, 16-bit stereo procedural PCM WAV (pre-rendered off `@MainActor`) transitioning toward float32 `AVAudioPCMBuffer` / `AVAudioSourceNode` streaming in Sprint 2.
- **Six Logical Mix Busses** (controlled via `AudioMixSettings` and persisted in `UserDefaults`):
  1. `Master` — global trim + soft-clip safety ceiling.
  2. `SFX` — weapons, impacts, shields, explosions, asteroid fractures, docking clamps, hull creaks.
  3. `Ambience` — shipboard reactor bed, fusion thruster burn, station hangar ventilation, phase-transit tunnel.
  4. `Music` — 5-state adaptive underscore (subtle, wide-stereo, zero fatigue).
  5. `UI` — tactile milled switch ticks, confirm/cancel relays, avionics state chimes, pip allocation ticks.
  6. `Comms / COVAS` — VHF radio squelch chirps and optional dry naval ship-computer telemetry callouts.
- **Dynamic Ducking Rules:** Incoming Radio Comms, Hull Critical Klaxon, Docking Clamp, and Transit Arrival Boom gently duck `Music` (`-5 dB`) and `Ambience` (`-3 dB`) with a smooth `~0.4 s` release.

---

## 2. Five-Hull Acoustic Signatures (`StarfallHullAudioProfile.swift`)

Every playable hull has a distinct acoustic personality (scaled further by installed Thruster grade):

| Hull ID | Ship | Core Character | Base Rate | Max Rate | Boost Rate | Cabin / Thruster Balance |
| --- | --- | --- | --- | --- | --- | --- |
| `sf1v_kestrel` | SF-1V Kestrel | Crisp nimble fighter turbine | `0.68` | `1.56` | `1.88` | Balanced (`0.36 / 0.50`) |
| `sf2a_viper` | SF-2A Viper | Aggressive twin-nacelle snarl | `0.78` | `1.74` | `2.00` | Hot exterior (`0.32 / 0.58`) |
| `sf4c_cobra` | SF-4C Cobra Mk IV | Warm frontier utility baritone | `0.62` | `1.48` | `1.76` | Grounded (`0.38 / 0.48`) |
| `sf7t_atlas` | SF-7T Atlas Barge | Heavy industrial reactor throb | `0.50` | `1.22` | `1.46` | Deep hull (`0.44 / 0.44`) |
| `sf9x_astrolabe` | SF-9X Astrolabe | Authoritative naval warship bass | `0.54` | `1.36` | `1.64` | Pressurized deck (`0.42 / 0.54`) |

- **Cockpit vs. Chase Perspective:** Switching to `.chase` camera attenuates interior cabin reactor/ventilation reflections (`×0.55`) and opens up exterior fusion thruster roar (`×1.25`).
- **High-G Structural Stress:** Above `3.6 G` local acceleration (boost burns, tight blue-zone turns), throttled titanium bulkhead micro-creaks give physical weight (*The Expanse* burn feel).

---

## 3. Adaptive Music & Underscore Matrix

| State | Trigger | Sonic Character |
| --- | --- | --- |
| **Deep Space Exploration** | Flying, not docked, no active hostile threat | Sparse, wide-stereo sub-harmonic bowed pad with slow glacial drift |
| **Station Approach** | Within `1,500 m` of an orbital ring station | Slightly warmer harmonic pad, reactor softened, subtle dock presence |
| **Docked Hangar** | `commander.isDocked == true` | Ventilation + structural resonance bed, underscore ducked `-6 dB` |
| **Combat Tension** | Hostile drone within combat range / attacking | Restrained rhythmic low pulse crossfades in cleanly over exploration bed |
| **Phase Transit** | `fsdCountdown > 0` or `hyperspaceTimer > 0` | `2.4 s` rising tension charge synced to countdown → cavernous `3.2 s` tunnel drone → sub-bass arrival boom + hull creak |

---

## 4. COVAS & Radio Comms Policy (Option A — Dry Naval Telemetry)

- Optional (`mixSettings.covasEnabled`, default `true`) and never chatty.
- Short, calm, aerospace-grade telemetry cues paired with distinct avionics chimes:
  - *Shields Offline*, *Shields Online*, *Hull Critical*, *Drive Charging*, *Docking Complete*, *Target Destroyed*, *Cargo Hold Full*, *Mass Locked*.
- Radio Comms ticker messages play a crisp bandpass-filtered VHF squelch chirp when delivered in-flight.

---

## 5. 60 FPS & Swift 6 Real-Time Audio Rules

1. **Zero Main-Thread Cold-Start Synthesis:** All procedural buffers are rendered inside `Task.detached(priority: .userInitiated)` and attached on `@MainActor` when ready.
2. **Silence Unused Loops:** Any ambience or music loop with effective gain `< 0.002` must be paused rather than idling silently at `volume = 0.0`.
3. **No Dead or Misleading Hooks:** Every synthesized effect must have a real, semantically accurate call site (never play shield hits on bare hull, never play UI confirm on failed transactions, never double-fire UI confirm + tractor scoop).
4. **Distance Attenuation:** External detonations and asteroid fractures attenuate over distance (`40 m` full punch → `1,200 m` muted distant thud).
5. **Interruption & Route Safety:** Cleanly pause/resume on `AVAudioSession` interruptions, headphone plug/unplug route changes, and `mediaServicesWereResetNotification`.
