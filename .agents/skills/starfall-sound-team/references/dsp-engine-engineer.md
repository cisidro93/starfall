# DSP & Real-Time Audio Systems Engineer

## Ownership
- `StarfallApp/Audio/StarfallAudioDSP.swift`
- `StarfallApp/Audio/StarfallSoundSynth.swift`
- `StarfallApp/Audio/StarfallSoundFoleySynth.swift`
- `StarfallApp/Audio/CockpitAudioManager.swift` (synthesis pipeline, pooling, session lifecycle)

## Rules
- **Off-Main-Thread Synthesis:** Never synthesize PCM WAV buffers synchronously inside `@MainActor init()`. Build `SynthesizedSoundBank` inside `Task.detached(priority: .userInitiated)` and attach players once back on `@MainActor`.
- **Seamless Loops:** Wrap all noise beds with equal-power crossfade (`renderSeamlessNoiseBed`) and keep tonal oscillator frequencies at integer cycles over the loop duration.
- **Click-Free One-Shots:** Always apply edge tapers (`applyEdgeTaper` or `renderOneShot`) and soft-clip saturation (`DSP.softClip`).
- **Idle CPU Savings:** Pause any loop whose effective volume drops below `0.002`.
- **Next Evolution (Sprint 2):** Migrate pooled `AVAudioPlayer`s to `AVAudioEngine` + `AVAudioMixerNode` 6-bus graph + zero-allocation `AVAudioSourceNode` continuous propulsion synthesis driven by a lock-free flight audio snapshot.
