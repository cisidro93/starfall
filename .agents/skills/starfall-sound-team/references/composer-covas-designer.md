# Adaptive Music & Comms/COVAS Designer

## Ownership
- Procedural adaptive underscore beds (`makeExplorationUnderscoreLoop`, `makeCombatTensionLoop`, `makePhaseTransitTunnelLoop`).
- VHF radio squelch/transmission cues (`makeRadioSquelch`) and optional dry naval COVAS telemetry spec.

## Design Rules
- **Restraint First:** Deep-space music should breathe—sparse low-harmonic pads, never busy melodies that clash with cockpit engines or comms.
- **Smooth Crossfades:** Fade exploration ↔ combat ↔ docked ↔ transit layers smoothly with low slew rates so state changes feel cinematic, never jarring.
- **Comms Discipline:** Radio squelch fires only during in-flight transmissions (never spams silently while docked). Duck music briefly when urgent warnings or comms arrive.
- **COVAS Policy:** Keep voice telemetry toggleable (`mixSettings.covasEnabled`), dry, crisp, and aviation-authentic (*The Expanse* naval CIC vibe).
