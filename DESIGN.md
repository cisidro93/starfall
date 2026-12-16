# Starfall Design System & Visual Specification (`DESIGN.md`)

**Status:** Canonical Phase 1 Contract  
**Target Platform:** 11-inch iPad (Landscape-only, `iOS 18.0+`, `GCController`-first with touch parity)  
**Canonical Implementation:** `StarfallApp/UI/StarfallTheme.swift`

---

## 1. Aesthetic North Star

Starfall's visual identity is **utilitarian naval spacecraft instrumentation**: *The Expanse* novels meeting *Elite Dangerous*, anchored in **Apollo/NASA telemetry precision**, **Dieter Rams / Braun functional clarity**, **Ron Cobb industrial iconography**, and ***Homeworld* tactical contrast**.

### Design Ethos
1. **Arm's-Length Legibility:** Every cockpit instrument, tactical table, and docked console is tuned for an 11-inch iPad held at arm's length while operating a physical game controller (`GCController`).
2. **Zero Decorative Neon Clutter:** Color communicates state, priority, and vector telemetry—never ambient sci-fi glow. Surfaces are matte titanium-slate; typography is crisp ice-white.
3. **Zero Glassmorphic Blur:** Real-time 3D RealityKit spaceflight runs at a locked `60 fps` (`16.6 ms` frame budget). Panels stay crisp, opaque (`1.0`) in docked/modal consoles or high-contrast translucent (`0.92`) on live flight HUDs—never blurred.
4. **Hardware-First Tactility:** Sharp corners, hairline borders, 45° chamfered instrument bezels, and `6 pt` L-shaped corner ticks make software panels read like milled avionics hardware.

---

## 2. Naval Titanium & Ice-White Palette

All UI surfaces, borders, typography, and telemetry states MUST pull exclusively from `StarfallTheme.Colors`. Raw SwiftUI palette colors are forbidden in UI views.

| Token | Hex | Alpha | Usage |
| --- | --- | --- | --- |
| `canvasVoid` | `#07090C` | `1.0` | Full-screen backdrop for docked, starport, and navigation consoles |
| `panelSurface` | `#0D1117` | `1.0` | Primary instrument panel background for modal and docked consoles |
| `panelSurfaceHUD` | `#0D1117` | `0.92` | Primary instrument panel background on the live flight HUD |
| `panelElevated` | `#141A22` | `1.0` | Raised headers, cards, active row surfaces, and button fills |
| `panelInset` | `#090C10` | `1.0` | Recessed telemetry wells, meters, and numeric readout slots |
| `hairline` | `#26303D` | `1.0` | Standard structural divider and inactive frame border |
| `hairlineStrong` | `#3D4E61` | `1.0` | Active container perimeter, bracket stroke, and selected row border |
| `focusRing` | `#EBF1F6` | `1.0` | Controller `isFocused` perimeter and active selection lock |
| `inkPrimary` | `#EBF1F6` | `1.0` | Ice-white primary labels, titles, and active telemetry values |
| `inkSecondary` | `#94A6B8` | `1.0` | Secondary metadata, units, and inactive navigation tabs |
| `inkMuted` | `#5A6B7D` | `1.0` | De-emphasized captions, disabled states, and coordinate grid lines |
| `accentSteel` | `#7C9BB5` | `1.0` | Naval titanium primary tactical accent |
| `statusNominal` | `#5EBA8A` | `1.0` | Nominal status, systems ready, and optimal maneuver band |
| `statusCaution` | `#D8A24A` | `1.0` | Caution state, drive charging, and amber warning telemetry |
| `statusAlert` | `#E04F33` | `1.0` | Alert state, hostile contact, and critical hull/shield warning |

### Semantic Tones (`StarfallTone`)
Five canonical semantic tones map directly to the palette above:
- `.neutral` — default telemetry (`inkPrimary` ink, `hairline` border, `panelElevated` fill)
- `.steel` — primary tactical action / highlight (`accentSteel` ink, `hairlineStrong` border, `panelElevated` fill)
- `.nominal` — optimal / online / safe (`statusNominal`)
- `.caution` — charging / warning / degraded (`statusCaution`)
- `.alert` — hostile / critical / overheat (`statusAlert`)

---

## 3. Geometry, Framing & Typography

### 3.1 Three-Radii Geometry (`StarfallTheme.Radius`)
Only three corner radii exist across all new and refactored Starfall UI:
- `none = 0 pt` — sharp instrument wells, status pips, flush split dividers
- `tight = 2 pt` — tactical list rows, terminal buttons, compact badges
- `panel = 4 pt` — primary MFD panel frames and console containers

Any other corner radius (`6`, `8`, `10`, `12`, `18`, capsule pills on instrument controls, etc.) is **forbidden** in `StarfallApp/UI/` (enforced by CI).

### 3.2 Hairlines, Chamfers & Corner Ticks (`StarfallTheme.Border`)
- **Hairline Weights (`0.75–1.5 pt`):**
  - `thin = 0.75 pt` — subtle internal telemetry dividers and grid rules
  - `standard = 1.0 pt` — default panel frames, rows, and button borders
  - `emphasis = 1.5 pt` — controller `isFocused` rings, active locks, and critical alerts
- **45° Chamfered Instrument Frames (`ChamferedInstrumentShape`):**
  - Key MFD panels and primary readouts use a 45° chamfer (`chamfer = 10.0 pt`, clamped safely to half of minimum dimension so small frames never invert).
  - Implemented as an `InsettableShape` so borders stroke cleanly inside bounds.
- **6 pt Tactical Corner Ticks (`TacticalCornerTicksShape`):**
  - `tickLength = 6.0 pt` L-shaped corner brackets rendered at all four corners of tactical enclosures, target lock frames, and active MFD panels.

### 3.3 Spacing Scale (`StarfallTheme.Spacing`)
Consistent `2/4/6/8/12/16/24 pt` rhythm:
- `xxs = 4 pt`, `xs = 6 pt`, `sm = 8 pt`, `md = 12 pt`, `lg = 16 pt`, `xl = 24 pt`.

### 3.4 Typography (`StarfallTheme.Typography`)
- **Stenciled Monospace Headers:** Uppercase monospace headers with deliberate letter-spacing (`tracking`), paired with crisp horizontal hairlines.
- **Tabular Numerals:** All numeric telemetry readouts MUST apply `.monospacedDigit()` so changing speeds, distances, shield percentages, and credits never jitter horizontally.
- **Minimum 14 pt Legible Baseline:** Per `STARFALL_BRIEF.md` §6, text on the 11-inch iPad baseline uses `>= 14 pt` monospace typography:
  - `stencilHeader`: `15 pt`, `.heavy`, `.monospaced`
  - `sectionTitle`: `16 pt`, `.bold`, `.monospaced`
  - `body`: `14 pt`, `.regular`, `.monospaced`
  - `label`: `14 pt`, `.semibold`, `.monospaced`
  - `telemetryValue`: `15 pt`, `.bold`, `.monospaced` + `.monospacedDigit()`
  - `telemetryHero`: `20 pt`, `.heavy`, `.monospaced` + `.monospacedDigit()`
  - `button`: `14 pt`, `.bold`, `.monospaced`

---

## 4. Hard Bans & Controller Parity

### 4.1 Forbidden UI Patterns (CI-Enforced on Added Lines in `StarfallApp/UI/`)
1. **Zero Blur Materials:** `.ultraThinMaterial`, `.thinMaterial`, `.regularMaterial`, `.thickMaterial`, `.ultraThickMaterial`, and `UIBlurEffect` are strictly banned.
2. **Zero Shadow Glow Halos:** `.shadow(...)` is strictly banned. Hierarchy comes from surface stepping (`canvasVoid` → `panelInset` → `panelSurface` → `panelElevated`) and `hairline` / `hairlineStrong` contrast.
3. **Zero Raw Rainbow Colors:** `Color.red`, `.orange`, `.yellow`, `.green`, `.mint`, `.teal`, `.cyan`, `.blue`, `.indigo`, `.purple`, `.pink`, `.brown`, shorthand `.foregroundStyle(.cyan)`, and raw `Color(red:...)` / `Color(hue:...)` / `Color(.sRGB...)` are banned outside `StarfallTheme.swift`.
4. **Zero Raw System Font Sizing:** `.font(.system(size: ...))` and `Font.system(size: ...)` are banned outside `StarfallTheme.swift`.
5. **Zero Non-Token Corner Radii:** Any `cornerRadius:` or `.cornerRadius(...)` value outside `{0, 2, 4}` is banned.

### 4.2 Controller Focus & Input Parity
- Every interactive row, tab, and button MUST model an explicit `isFocused: Bool` state (in addition to `isSelected: Bool` and `isDisabled: Bool`).
- Focused controls render a crisp `focusRing` (`#EBF1F6`) `1.5 pt` perimeter and elevated surface contrast so D-pad / cockpit panel navigation is unmistakable without relying on hover or touch-only cues.

### 4.3 Five Canonical MFD Primitives (`StarfallApp/UI/StarfallTheme.swift`)
1. `StarfallPanelFrame` — MFD container with optional uppercase stenciled header bar, `isHUD` (`0.92` vs `1.0` alpha), optional `ChamferedInstrumentShape`, `6 pt` `TacticalCornerTicksShape`, and `isFocused` stroke.
2. `StarfallTacticalRow` — Instrument/contact row with `Radius.tight` (`2 pt`), `panelElevated`/`panelInset` fill, `hairlineStrong` selection border, and `focusRing` focus border.
3. `StarfallTerminalButton` — Tactile cockpit/console button with `Radius.tight` (`2 pt`), `Typography.button`, explicit `isFocused` / `isSelected` / `isDisabled` states, and zero shadows.
4. `StarfallTelemetryReadout` — Recessed (`panelInset`) or inline telemetry readout with uppercase label, tabular `.monospacedDigit()` value, optional unit, and semantic `StarfallTone`.
5. `StarfallStatusPip` — Sharp `0 pt`/`2 pt` rectangular instrument indicator (never a bubbly pill) with optional uppercase status label.

---

## 5. Preferred Original Starfall Glossary (House Style)

Starfall is original IP (`STARFALL_BRIEF.md` §2). All **new code, UI labels, Codex entries, and Phase 2+ UI refactors** MUST adopt the Preferred Original Starfall terms below while preserving existing serialized save keys and public package APIs.

### Non-Breaking Compatibility Guarantee
- **Save Schema (`CommanderSaveData` in `StarfallApp/Core/CommanderProfile.swift`):** Existing `Codable` property names (`fsdGrade`, `currentHullID`, `ownedHullIDs`, `cargoHold`, `commanderName`, `unclaimedBountiesCR`, `currentSystemRawID`, `shieldGrade`, `thrusterGrade`, `weaponGrade`, `activeMissions`) MUST remain intact on disk (`Documents/starfall_commander_save.json`) unless an explicit versioned migration is planned.
- **`StarfallGalaxy` Public API:** Package types (`Economy`, `Security`, `StationType`, `SystemID`, `Galaxy`) and deterministic `SplitMix64` draws MUST remain intact.
- **Existing Ship & Commodity IDs:** Catalog IDs (`sf1v_kestrel`, `sf2a_viper`, `sf4c_cobra`, `sf7t_atlas`, `sf9x_astrolabe`, `painite_ore`, `void_opals`) MUST remain intact in `cargoHold` and `ownedHullIDs` / `currentHullID`. New hulls added in future releases use original `SF-## <OriginalName>` designations.

### House-Style Mapping

| Legacy / Familiar Repo Term | Existing Code Identifier (Preserve for Compatibility) | Preferred Original Starfall Term (New Code & Copy) |
| --- | --- | --- |
| Frame Shift Drive / FSD | `fsdGrade`, `isFSDCharging` | **Tachyon Drive** (or **Jump Drive** / **Phase Drive**) |
| Supercruise | `supercruise`, `SUPERCRUISE` | **In-System Cruise** (or **Tachyon Cruise**) |
| Witch-Space / Hyperspace Conduit | `HyperspaceWitchSpaceOverlay` | **Phase Transit** (or **Transit Corridor**) |
| EVE Overview | `EveTacticalOverviewPanel` | **Tactical Contact Table** (or **Sensor Contact Overview**) |
| Mail-Slot | Docking aperture strings | **Docking Aperture** |
| GALNET Archive | Codex / news strings | **Starfall Dispatch** (or **System Telemetry Feed**) |
| Blue Zone | `isInBlueZone` | **Optimal Turn Band** (or **Maneuver Sweet Spot**) |
| Elite Ranks (`HARMLESS`..`ELITE`, `ELITE TYCOON`) | Rank display helpers | **Guild Standing / Pilot Grades** (original tier ladder) |
| Painite / Void Opals | `painite_ore`, `void_opals` | **Core Crystal Ore / Deep-Veined Opal** (preserve IDs in `cargoHold`) |
| Bi-Weave Shield / Overcharged Array | `shieldGrade`, `weaponGrade` | **Rapid-Cycle Shield / High-Output Array** |
| Cobra Mk IV / Viper | `sf4c_cobra`, `sf2a_viper` | Preserve IDs in saves; new hulls use `SF-## <OriginalName>` |

---

## 6. Interview-First Gameplay Design Rule

Per `STARFALL_BRIEF.md` §1 (*"Ask, don't assume"*):
- **Never silently invent or alter gameplay rules.**
- Before modifying gameplay mechanics, flight tuning defaults, economy/combat balance, ship stats, controller mappings, art direction, pilot rank ladders, or save formats, **stop and interview the user** with clear options, trade-offs, and impacts on existing saves.
- Visual and structural architecture work (such as Phase 1 theme tokens and Phase 2+ pure-UI refactors) must preserve identical gameplay behavior unless the user explicitly approves a gameplay change.
