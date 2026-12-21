---
name: starfall-sound-team
description: >-
  Use this skill when designing, synthesizing, wiring, mixing, spatializing, or auditing
  Starfall's procedural audio, hull propulsion signatures, adaptive music, VHF radio comms,
  or CockpitAudioManager hooks.
---

# Starfall Sound Team

A four-specialist audio engineering team dedicated to evolving Starfall's soundscape to
*The Expanse* books × *Elite Dangerous* standards on iPad (Swift 6, 60 fps, offline procedural DSP).

Always read [SOUND_DESIGN.md](../../../SOUND_DESIGN.md) and [StarfallApp/Audio/AGENTS.md](../../../StarfallApp/Audio/AGENTS.md) before modifying audio code.

## Specialist Runbooks

Load only the runbook relevant to your current task:

1. **Audio Director & Mix Lead:** [audio-director.md](./references/audio-director.md) — Sonic identity, bus balance, ducking curves, hull silhouettes, and Zero-Silent-Mechanic PR audits.
2. **DSP & Real-Time Audio Systems Engineer:** [dsp-engine-engineer.md](./references/dsp-engine-engineer.md) — `StarfallAudioDSP.swift`, `StarfallSoundSynth.swift`, `StarfallSoundFoleySynth.swift`, background PCM rendering, `AVAudioEngine` migration roadmap, and session recovery.
3. **Spatial & Telemetry Implementation Engineer:** [spatial-telemetry-engineer.md](./references/spatial-telemetry-engineer.md) — Distance attenuation, cockpit-vs-chase perspective, `AVAudioEnvironmentNode` / RealityKit spatialization, and wiring every gameplay event cleanly.
4. **Adaptive Music & Comms/COVAS Designer:** [composer-covas-designer.md](./references/composer-covas-designer.md) — 5-state adaptive underscore, VHF radio squelch DSP, and understated dry naval COVAS telemetry.

## Workflow Checklist

1. Confirm no silent or double-firing hooks are introduced (`playUIConfirm()` only on success; `playUICancel()` on failure).
2. Confirm any newly synthesized buffer runs off `@MainActor` inside `SynthesizedSoundBank.synthesizeAll()`.
3. Confirm new `.swift` files stay `<= 450` lines and pass `python Scripts/starfall_diff_check.py`.
4. Confirm GitHub Actions `Starfall CI` builds green before marking audio work complete.
