# Starfall Audio Rules (`StarfallApp/Audio/`)

These rules apply whenever creating or editing files under `StarfallApp/Audio/`.

1. **No Main-Thread Cold-Start Synthesis:** All procedural PCM/WAV synthesis must run off `@MainActor` (e.g., `Task.detached(priority: .userInitiated)` building a `Sendable` bank), then attach players on `@MainActor`.
2. **Pause Silent Loops:** Any continuous loop with effective target gain `< 0.002` must be paused instead of playing silently.
3. **File Size & Modularity:** Keep every Swift file `<= 450` lines (hard ceiling `500`). Split DSP primitives, core SFX, foley/music, hull profiles, and playback management cleanly.
4. **Swift 6 Strict Concurrency:** Keep `CockpitAudioManager` `@MainActor`, keep synthesis helpers `nonisolated` and `Sendable`-safe, and avoid unsafe cross-actor mutations.
5. **No Dead or Miswired Hooks:** Every public `play*` method must have an active, semantically accurate call site. Never fire `playUIConfirm()` on failed transactions or double-fire it with `playTractorScoop()`.
6. **Verify Before Merging:** Run `python Scripts/starfall_diff_check.py` and confirm `Starfall CI` builds green.
