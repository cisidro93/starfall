# Starfall Architecture & Design Decision Log (`DECISIONS.md`)

**Scope:** Phase 1 Foundation Decisions (`D-001` through `D-007`)  
**Policy:** Decisions recorded here govern all Phase 1 deliverables and subsequent Phase 2+ UI/architecture work unless explicitly amended by a later logged decision.

---

### D-001 — Naval Titanium & Ice-White Palette and Zero-Blur / Zero-Shadow-Glow Visual Policy
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Existing HUD and console views accumulated ad-hoc SwiftUI rainbow colors (`.cyan`, `.orange`, `.yellow`, `.purple`, `.green`), translucent blur materials, and glow shadows. On an 11-inch iPad in real-time 3D spaceflight, heavy blur materials and shadow halos compete for the `16.6 ms` frame budget and reduce arm's-length legibility against bright starfields.
- **Decision:** Standardize on the **Naval Titanium & Ice-White** 15-token palette (`canvasVoid` `#07090C`, `panelSurface` `#0D1117` at `1.0` docked / `0.92` live HUD, `panelElevated` `#141A22`, `panelInset` `#090C10`, `hairline` `#26303D`, `hairlineStrong` `#3D4E61`, `focusRing` `#EBF1F6`, `inkPrimary` `#EBF1F6`, `inkSecondary` `#94A6B8`, `inkMuted` `#5A6B7D`, `accentSteel` `#7C9BB5`, `statusNominal` `#5EBA8A`, `statusCaution` `#D8A24A`, `statusAlert` `#E04F33`) and ban all SwiftUI/UIKit blur materials, `.shadow(` glow halos, and raw rainbow colors in `StarfallApp/UI/`.
- **Rationale / Consequences:** Delivers Apollo/NASA and Dieter Rams functional clarity, eliminates GPU blur passes, and establishes high-contrast visual separation solely via surface stepping and crisp borders.

---

### D-002 — Three-Radii Geometry (`0 / 2 / 4 pt`), `0.75–1.5 pt` Hairlines, 45° Chamfered Instrument Frames & `6 pt` Tactical Corner Ticks
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Unconstrained corner radii (`6`, `8`, `12`, `18`, capsule pills) and inconsistent stroke widths dilute the hard-edged spacecraft instrument aesthetic.
- **Decision:** Restrict all UI geometry to three corner radii (`none = 0 pt`, `tight = 2 pt`, `panel = 4 pt`), standardize border weights to `0.75–1.5 pt` (`thin = 0.75`, `standard = 1.0`, `emphasis = 1.5`), introduce `ChamferedInstrumentShape` (45° chamfered `InsettableShape`) for key MFD bezels, and standardize `6 pt` L-shaped `TacticalCornerTicksShape` corner brackets for tactical enclosures.
- **Rationale / Consequences:** Panels look cohesive across HUD, Starport Services, and Holo-Map screens; CI can deterministically reject non-token `cornerRadius` values on added UI lines.

---

### D-003 — Canonical Theme Token Module (`StarfallApp/UI/StarfallTheme.swift`) and Five MFD Primitives
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Without a single shared UI primitive library, each screen re-implements panel containers, buttons, rows, and numeric readouts with slightly different colors, fonts, and controller focus handling.
- **Decision:** Create `StarfallApp/UI/StarfallTheme.swift` (`<= 380` lines, pure `import SwiftUI`) exporting `StarfallTone`, `StarfallTheme` (`Colors`, `Radius`, `Spacing`, `Border`, `Typography` with `>= 14 pt` monospace + `.monospacedDigit()`), `ChamferedInstrumentShape`, `TacticalCornerTicksShape`, and five canonical MFD primitives: `StarfallPanelFrame`, `StarfallTacticalRow`, `StarfallTerminalButton`, `StarfallTelemetryReadout`, and `StarfallStatusPip`—each modeling explicit `isFocused: Bool` controller states.
- **Rationale / Consequences:** Phase 2+ view refactors gain drop-in, Swift 6-safe building blocks with guaranteed `GCController` focus parity and zero manual edits to `project.yml` (auto-discovered by XcodeGen).

---

### D-004 — 400–500 Line New-File Ceiling and Standalone Zero-Behavior-Change Refactor Rule for Existing Large Files
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Five existing files have grown past maintainable bounds (`FlightHUDView.swift` 1,570L, `CombatSystem.swift` 1,339L, `SpaceSceneView.swift` 981L, `HoloNavigationMapView.swift` 914L, `StarportServicesView.swift` 818L). Mixing structural splits with visual redesigns or gameplay changes makes regressions hard to isolate on iPad.
- **Decision:** Enforce a `400–500` line target ceiling for all new Swift files (`> 500` lines triggers an advisory warning in CI), and require any refactor of an existing `> 500`-line file to be performed as a **standalone, zero-behavior-change commit/PR** before layering `StarfallTheme` redesigns or new features.
- **Rationale / Consequences:** Keeps diffs reviewable, localizes Swift 6 compiler load, and ensures gameplay/physics/input parity can be verified independently of visual polish.

---

### D-005 — Swift 6 Strict Concurrency (`@MainActor` / `Sendable`) and Small/Flat SwiftUI `body` Discipline
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Starfall compiles with `SWIFT_VERSION: "6.0"` on macOS CI runners (`Xcode 16.4`) where no local Mac/Xcode exists for quick iteration. Complex SwiftUI `body` closures (such as inline `.first(where:)` calls) and implicit isolation mismatches have previously caused Swift 6 type-checker crashes and compiler errors.
- **Decision:** Require `@MainActor` isolation on all `ObservableObject` controllers, `Sendable` conformance with immutable `let` properties on cross-boundary data models and custom `Shape`/`InsettableShape` types, small/flat SwiftUI `body` implementations backed by extracted subviews and `private var` computed properties, and omission of `#Preview` macros in shared theme files.
- **Rationale / Consequences:** Prevents CI-only Swift 6 compiler hangs and concurrency diagnostics before code reaches `xcodebuild`.

---

### D-006 — Diff-Only CI Guardrail (`Scripts/starfall_diff_check.py`) — Blocking UI Regressions vs Non-Blocking Advisory Warnings
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Existing Phase 0/Milestone views still contain legacy colors, corner radii, and >500-line files that are intentionally untouched during Phase 1. A whole-repo linter would immediately fail CI on legacy code.
- **Decision:** Implement `Scripts/starfall_diff_check.py` (Python 3 stdlib, `--self-test`, `--base`, `--staged`, UTF-8 safe on Windows and macOS) to inspect **only newly added `+` lines** in unified diffs:
  - **Blocking (`exit 1`):** Raw rainbow colors, `.font(.system(size:))` / `Font.system(size:)`, `.shadow(`, non-token `cornerRadius` outside `{0, 2, 4}`, and heavy blur materials in added lines under `StarfallApp/UI/*.swift` (excluding `StarfallTheme.swift`).
  - **Non-blocking advisory (`[WARNING]`, `exit 0`):** Third-party IP/brand term hits and newly added `.swift` files exceeding `500` lines (scoped to `*.swift` only so documentation and scripts stay warning-free).
  - Run `--self-test` and `--base` fast-fail right after `actions/checkout@v4` (`fetch-depth: 0`) in `.github/workflows/ci.yml`.
- **Rationale / Consequences:** Protects Phase 1 zero-regression boundaries immediately while enforcing design discipline on every future line added to `StarfallApp/UI/`.

---

### D-007 — Preferred Original Starfall Glossary (Non-Breaking Save Keys) & Interview-First Gameplay Design Rule
- **Date / Status:** 2026-12-16 · Accepted
- **Context:** Early prototype copy and identifiers mixed original Starfall names with familiar genre shorthand (*Frame Shift Drive*, *Supercruise*, *Witch-Space*, *Mail-Slot*, *EVE Overview*, *GALNET*, *Blue Zone*, *Painite*, *Void Opals*). At the same time, `Documents/starfall_commander_save.json` and `StarfallGalaxy` rely on stable keys and IDs.
- **Decision:** Adopt the **Preferred Original Starfall Glossary** (`DESIGN.md` §5) as the house style for all new code, copy, and Phase 2+ UI while strictly preserving existing `CommanderSaveData` `Codable` keys (`fsdGrade`, `currentHullID`, `ownedHullIDs`, `cargoHold`, etc.), `StarfallGalaxy` APIs, and catalog IDs (`sf1v_kestrel`, `sf2a_viper`, `sf4c_cobra`, `sf7t_atlas`, `sf9x_astrolabe`, `painite_ore`, `void_opals`). Pair this with the **Interview-First Gameplay Design Rule**: stop and interview the user before changing any gameplay mechanic, tuning default, balance curve, controller map, art direction, or save format.
- **Rationale / Consequences:** Moves Starfall steadily toward 100% original IP without breaking player saves or making unrequested gameplay changes.
