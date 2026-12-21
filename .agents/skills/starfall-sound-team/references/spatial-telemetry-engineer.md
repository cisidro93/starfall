# Spatial & Telemetry Implementation Engineer

## Ownership
- All `CockpitAudioManager` call sites across `CombatSystem`, `SpaceSceneView`, `ControllerInputManager`, `CommanderProfile`, `StarportServicesView`, `HoloNavigationMapView`, `FlightTuningDrawerView`, and `PauseOverlayView`.
- Distance attenuation, cockpit-vs-chase perspective, and future `AVAudioEnvironmentNode` / RealityKit `SpatialAudioComponent` emitters.

## Integration Rules
- **Semantic Accuracy:** Shield hits play `playShieldHit()`; bare-hull hits play `playHullWarning()`; shield breaks play `playShieldCollapse()`; full shield regen plays `playShieldOnline()`.
- **Mining Distinctness:** Never use ship explosions for asteroids—use `playAsteroidCrack()` at 50% integrity and `playAsteroidShatter()` at 0%.
- **UI Parity:** Every modal, map tab, tuning drawer, pause screen, and Starport control uses `playUINavTick()`, `playUIConfirm()` (on success only), and `playUICancel()` (on cancel/rejection).
- **Distance Roll-Off:** Pass true distance in metres into `playExplosion(distanceMetres:)` so distant kills sound cavernous and far away.
- **Perspective:** Pass active `hullID`, `isChaseCam`, `isInCombat`, `localGForce`, and `stationDistance` into `updateFlightAudio(...)`.
