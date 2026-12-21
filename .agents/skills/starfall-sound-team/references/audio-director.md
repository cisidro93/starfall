# Audio Director & Mix Lead

## Ownership
- `SOUND_DESIGN.md` (Starfall Sound Bible)
- Mix balance across the 6 logical busses (`Master`, `SFX`, `Ambience`, `Music`, `UI`, `Comms`)
- Five-hull acoustic identity (`StarfallHullAudioProfile.swift`)
- **Zero-Silent-Mechanic Audit** on every gameplay feature change

## Audit Checklist Before Sign-Off
- Does every new mechanic (toggle, warning, weapon, mining state, modal, transaction) have intentional, distinct audio feedback?
- Are there any unused synthesized players or methods in `CockpitAudioManager`?
- Do UI confirmations fire **only** after validation succeeds, with zero double-firing alongside `playTractorScoop()` or `playBoostSurge()`?
- Do docked/combat/transit transitions preserve `-16 LUFS` comfort and never fatigue the pilot over a 60-minute iPad session?
- Are there zero abrupt clicks, dead silences during countdowns (e.g., transit drive charge), or clipped peaks?
