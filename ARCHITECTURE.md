# Starfall Technical Architecture (`ARCHITECTURE.md`)

**Status:** Canonical Phase 1 Contract  
**Build Targets:** `StarfallGalaxy` (Swift 6 Package) + `Starfall` (`iOS 18.0+`, Landscape iPad-only `TARGETED_DEVICE_FAMILY: "2"`, Swift `6.0`, Xcode `16.4`)

---

## 1. System & Module Architecture

Starfall separates pure deterministic galaxy simulation from Apple-platform 3D rendering, audio, controller input, and SwiftUI cockpit interfaces.

```
┌─────────────────────────────────────────────────────────────────────────┐
│ StarfallApp (iOS 18.0+ / Swift 6.0 / XcodeGen auto-discovered sources)  │
│                                                                         │
│  UI/ (SwiftUI Overlays)                                                 │
│   ├── StarfallTheme.swift        (Canonical tokens, shapes, 5 MFD views)│
│   ├── FlightHUDView.swift        (Live HUD, reticle, sensor disc, table)│
│   ├── StarportServicesView.swift (Station market, shipyard, outfitting) │
│   ├── HoloNavigationMapView.swift(Sector grid, orrery, galaxy chart)    │
│   ├── DebugOverlayView.swift     (FPS, frame ms, thermal state, RAM)    │
│   └── FlightTuningDrawerView.swift                                      │
│         │                                                               │
│         ▼                                                               │
│  Controllers / Managers (@MainActor ObservableObject)                   │
│   ├── Scene/      SpaceSceneView (non-AR RealityView, 60 Hz sim loop),  │
│   │               SolSceneBuilder, StarfieldGenerator                   │
│   ├── Core/       CommanderProfile (persistence), FloatingOrigin        │
│   ├── Navigation/ NavigationWaypointManager                             │
│   ├── Input/      ControllerInputManager (GCController), InputState     │
│   ├── Flight/     FlightModel (6DOF physics), ShipEntityBuilder         │
│   ├── Combat/     CombatSystem (drones, mining, loot, traffic, pips)    │
│   └── Audio/      CockpitAudioManager (AVAudioEngine procedural audio)  │
└─────────────────────────────────────────────────────────────────────────┘
          │ imports Sendable value API
          ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ StarfallGalaxy (Pure Swift 6 Package — Zero Apple UI/Graphics Imports)  │
│   Deterministic SplitMix64 Milky Way (~113B stars), Catalogue, Bodies,  │
│   Settlement, Naming, Route Planner, GalaxyMapRenderer, 14 unit tests   │
└─────────────────────────────────────────────────────────────────────────┘
```

### Key Runtime Invariants
1. **Pure Simulation Package (`StarfallGalaxy`):** Zero UIKit, SwiftUI, RealityKit, or Metal imports. Tested independently via `cd StarfallGalaxy && swift test -v`. `Galaxy` is a `Sendable` value type using `SplitMix64` for permanent deterministic generation.
2. **Non-AR RealityKit `RealityView` & Fixed 60 Hz Tick:** `SpaceSceneView` drives a fixed 60 Hz simulation step independent of SwiftUI render cadence, targeting locked `60 fps` (`<= 16.6 ms` frame budget) on M1+ iPads.
3. **Double-Precision Floating Origin:** World coordinates are stored in `SIMD3<Double>` (`WorldPositionComponent`). When the player drifts beyond the `2,000 m` recentre threshold, the world recentres around the player so RealityKit `Float` scene transforms remain jitter-free across planetary and interplanetary distances.
4. **Offline Persistence:** Commander state is persisted locally to `Documents/starfall_commander_save.json` via `CommanderSaveData: Codable, Sendable`. Existing `Codable` field names and catalog IDs are preserved across UI/architecture phases.

---

## 2. Verified File Inventory & Line Counts

Measured against `StarfallApp/` at Phase 1 baseline (`HEAD 56ee110`). Five existing files exceed the `500`-line architectural ceiling and are designated as **Phase 2+ standalone refactor targets**:

### Oversized Files (`> 500` Lines — Refactor Candidates)

| File | Current Lines | Primary Responsibilities |
| --- | ---: | --- |
| `StarfallApp/UI/FlightHUDView.swift` | **1,570** | `FlightHUDTelemetry`, spatial markers, sensor disc, tactical contact table, PIPS, throttle, touch sticks |
| `StarfallApp/Combat/CombatSystem.swift` | **1,339** | Combat drones, return fire, asteroids, tractor canisters, friendly traffic, `PowerDistributorState`, `OverviewContactItem` |
| `StarfallApp/Scene/SpaceSceneView.swift` | **981** | `SceneController`, `AutopilotFlightMode`, RealityKit `RealityView`, 60 Hz sim loop, projection & jump sequencing |
| `StarfallApp/UI/HoloNavigationMapView.swift` | **914** | Sector grid, system orrery, galaxy star chart, waypoint directory & inspector |
| `StarfallApp/UI/StarportServicesView.swift` | **818** | Docked hangar header, commodities market, 5-hull shipyard, mission board, outfitting, codex |

*(Note: `CommanderProfile.swift` at `650` lines and `SolSceneBuilder.swift` at `621` lines also exceed `500` lines and should follow the same splitting rule when next modified significantly.)*

### Complete `StarfallApp/` File Inventory

| File | Lines | Layer |
| --- | ---: | --- |
| `StarfallApp/UI/FlightHUDView.swift` | 1,570 | UI |
| `StarfallApp/Combat/CombatSystem.swift` | 1,339 | Combat |
| `StarfallApp/Scene/SpaceSceneView.swift` | 981 | Scene |
| `StarfallApp/UI/HoloNavigationMapView.swift` | 914 | UI |
| `StarfallApp/UI/StarportServicesView.swift` | 818 | UI |
| `StarfallApp/Core/CommanderProfile.swift` | 650 | Core |
| `StarfallApp/Scene/SolSceneBuilder.swift` | 621 | Scene |
| `StarfallApp/Navigation/NavigationWaypointManager.swift` | 406 | Navigation |
| `StarfallApp/Input/ControllerInputManager.swift` | 388 | Input |
| `StarfallApp/Scene/StarfieldGenerator.swift` | 328 | Scene |
| `StarfallApp/Flight/FlightModel.swift` | 292 | Flight |
| `StarfallApp/Audio/CockpitAudioManager.swift` | 288 | Audio |
| `StarfallApp/Flight/ShipEntityBuilder.swift` | 268 | Flight |
| `StarfallApp/UI/DebugOverlayView.swift` | 248 | UI |
| `StarfallApp/UI/FlightTuningDrawerView.swift` | 176 | UI |
| `StarfallApp/SolOverviewView.swift` | 159 | UI (legacy Sol list) |
| `StarfallApp/Input/InputState.swift` | 61 | Input |
| `StarfallApp/Core/FloatingOrigin.swift` | 27 | Core |
| `StarfallApp/StarfallApp.swift` | 12 | App Entry |

---

## 3. File Size Ceiling & Standalone Zero-Behavior-Change Refactor Rule

### 3.1 400–500 Line Ceiling for New Swift Files
- Every **new** Swift file targets **400–500 lines maximum** (with `StarfallTheme.swift` strictly `<= 380` lines).
- `Scripts/starfall_diff_check.py` emits an advisory warning whenever any newly added `.swift` file exceeds `500` lines.
- Each file should own one cohesive subsystem, panel group, or view domain.

### 3.2 Standalone Zero-Behavior-Change Refactor Rule
When touching any existing file above `500` lines (`FlightHUDView.swift`, `CombatSystem.swift`, `SpaceSceneView.swift`, `HoloNavigationMapView.swift`, `StarportServicesView.swift`, `CommanderProfile.swift`, `SolSceneBuilder.swift`):
1. **Split First, Redesign/Extend Second:** The structural split MUST occur as a **standalone, zero-behavior-change commit/PR** before layering visual redesigns (`StarfallTheme` adoption) or new gameplay mechanics on top.
2. **Mechanical Decomposition:** Extract existing cohesive subviews or subsystems (for example, `SensorDiscConsoleView.swift`, `TacticalOverviewPanelView.swift`, `SpatialTargetMarkersView.swift`) into `<= 400–500`-line files without altering state, math, bindings, or copy.
3. **Verify Parity:** Confirm `swift test`, `xcodegen generate`, `xcodebuild build`, and on-device iPad smoke verification pass identically before starting feature or visual work in the split files.

---

## 4. Swift 6 Strict Concurrency & SwiftUI `body` Discipline

Starfall builds with `SWIFT_VERSION: "6.0"` under Xcode `16.4`. To prevent concurrency errors and Swift compiler type-checker timeouts/crashes observed on CI:

1. **Explicit `@MainActor` Managers:**
   - All `ObservableObject` controllers and state holders (`CommanderProfile`, `NavigationWaypointManager`, `SceneController`, `DebugMetrics`, `ControllerInputManager`, `CockpitAudioManager`) remain `@MainActor`-isolated.
2. **`Sendable` Cross-Boundary Value Types:**
   - All telemetry snapshots, catalog structs, save structs, shapes, and theme tokens (`ShipSpec`, `FlightHUDTelemetry`, `OverviewContactItem`, `SensorDiscContact`, `NavigationWaypoint`, `CommanderSaveData`, `StarfallTone`, `ChamferedInstrumentShape`, `TacticalCornerTicksShape`) MUST conform to `Sendable` with immutable `let` properties where applicable.
   - Custom `InsettableShape` / `Shape` implementations MUST use `let` stored properties and return new instances from `inset(by:)` rather than mutating `self`.
3. **Small, Flat SwiftUI `body` Expressions:**
   - Keep `var body: some View` short and shallow.
   - Extract multi-section layouts into focused `private struct` subviews or dedicated files.
   - Move non-trivial inline expressions (such as `.first(where:)`, multi-branch formatting, ternary chains, or conditional color/title selection) into simple `private var` computed properties or helper methods outside `body` so the Swift 6 type-checker never stalls on nested closures.
   - Avoid `#Preview` macros in shared theme/library files to keep headless Release CI builds clean.

---

## 5. XcodeGen & CI Pipeline Integration

1. **Automatic Source Discovery (`project.yml`):**
   - `project.yml` specifies `sources: - path: StarfallApp`. Any `.swift` file added under `StarfallApp/` (including `StarfallApp/UI/StarfallTheme.swift` and future split subviews) is automatically compiled by `xcodegen generate` with **zero edits to `project.yml`** and **zero hand-edits to `.xcodeproj`**.
2. **CI Pipeline Order (`.github/workflows/ci.yml` on `macos-15`):**
   1. `actions/checkout@v4` with `fetch-depth: 0` (ensures commit history is present for diff base resolution).
   2. **Fast-Fail Diff-Check Guardrail:** `python3 Scripts/starfall_diff_check.py --self-test` followed by `python3 Scripts/starfall_diff_check.py --base "$BASE_REF"`. Fails fast before Xcode setup if newly added UI lines violate `DESIGN.md` rules.
   3. **Pure Swift Package Tests:** `cd StarfallGalaxy && swift test -v`.
   4. **Project Generation:** `xcodegen generate`.
   5. **Unsigned iOS Release Build:** `xcodebuild build -project Starfall.xcodeproj -scheme Starfall -configuration Release -sdk iphoneos -derivedDataPath DerivedData CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO`.
   6. **Artifact Packaging:** Packages `Payload/Starfall.app` into `Starfall_Unsigned.ipa` and uploads it as a 30-day GitHub Actions artifact for Signulous iPad sideloading.
