# Implementation Plan: Arena Risk Progression, HUD & Loading Menu Upgrade

**Branch**: `006-arena-risk-upgrades` | **Date**: 2026-12-20 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/006-arena-risk-upgrades/spec.md`

## Summary

Add carry weight risk, session upgrades, sweeping laser hazards, a live HUD, and a refined fixed-height menu while preserving the existing economy and arena containment:

1. **Config (`src/shared/GameConfig.luau`)**: add typed `Carry` speed fields, `Upgrades` pad config (additive `CostStep` scaling), `SecurityLasers` config, retuned `Environment` (zero-overlap dark cyber walls + 0.6-stud offset Neon trim, brighter slate `SmoothPlastic` floor, twilight lighting, retuned `NeonBloom`), and `Menu` camera/fixed-panel/ActionSlot/chat-outline settings.
2. **State ownership (`src/server/DepositZone.luau`)**: own per-player `MaxBagSize` (synced to `leaderstats.MaxBagSize`), `speedBonus`, `updateWalkSpeed(player)`, and `resetCarriedCores(player)`; keep banking rewards (10/35/100) unchanged.
3. **New server modules**: `Upgrades.luau` (debounced pad purchases + overhead labels) and `SecurityLasers.luau` (four symmetric TweenService-swept red Neon beams + debounced hit penalty), wired in `init.server.luau` via `require(script:WaitForChild(...))`.
4. **Arena polish (`src/server/Environment.luau`)**: shorten east/west walls to eliminate corner overlap, restyle walls/trim/floor/lighting/bloom while preserving collision groups and the four invisible 16×4 barriers.
5. **Client**: new `Hud.client.luau` (event-driven `CASH: $X` / `BAG: X/Y`, hidden during menu) and updated `MainMenu.client.luau` (higher center-framing camera, fixed-height panel with stable `ActionSlot`, loading-bar→`ENTER HEIST` swap, white bold text with dark stroke, pill secondary buttons, CoreGui Chat hide/restore, and `Custom` follow-camera restoration with player `Humanoid` subject on `ENTER HEIST`/close/cleanup).

## Technical Context

**Language/Version**: Luau (`--!strict`) on Roblox Studio / Roblox server and client runtimes
**Primary Dependencies**: Roblox services and classes: `Players`, `ReplicatedStorage`, `Workspace`, `Lighting`, `TweenService`, `PhysicsService`, `StarterGui`, `ProximityPrompt`, `BillboardGui`, `Part`, `Folder`, `IntValue`, `Humanoid`, `BasePart`, `ScreenGui`, `CanvasGroup`, `Frame`, `TextLabel`, `TextButton`, `UIStroke`, `UICorner`, `UIGradient`, `UIScale`, `UIListLayout`, `UIPadding`, `UISizeConstraint`; existing `GameConfig`, `CoreSpawner`, `DepositZone`, `Environment`; Rojo 7.8.0 via `default.project.json`
**Storage**: No persistence. Tunables in `ReplicatedStorage.Shared.GameConfig`; world/folder instances in `Workspace`; server-private per-player carry/upgrade state in `DepositZone` and `Upgrades`; `leaderstats.Cash`/`BagCount`/`MaxBagSize` `IntValue`s; client UI state in `PlayerGui`
**Testing**: Manual Roblox Studio scenarios; static Roblox API allowlist/forbidden-pattern audit; `--!strict` and strict UTF-8 no-BOM checks for all `.luau` files under `src/`; Rojo 7.8.0 build check; regression checks for rewards/radius/bag/collision groups/barriers/`default.project.json`
**Target Platform**: Roblox server and client (Studio playtest and live servers), low-end target Intel UHD 620 / 8 GB RAM
**Project Type**: Single Rojo-synced Roblox game project
**Performance Goals**: No `RenderStepped`/`Heartbeat` loops. Lasers use reusable reversing `TweenService` tweens; HUD updates only on `ValueChanged`/child events; upgrade/laser/pad init is idempotent with fixed instance counts; all connections/tweens are released on player leave/cleanup.
**Constraints**: Locked values — `Carry` (`BaseWalkSpeed = 16`, `WeightPenaltyPerCore = 1.0`, `MinWalkSpeed = 9`, preserved `Core.Carry.MaxBagSize = 5`); `Upgrades` additive `CostStep` (`BagUpgradePad` 100/50, levels `{8,12}`; `SpeedUpgradePad` 75/50, +4/level, cap 32; positions `(-7, 0.15, 8)` and `(7, 0.15, 8)`); 4 symmetric beams `1.2×6×1.2` at `Y = 3` on the four arena sides — North `X` sweep at `Z = -32`, South `X` sweep at `Z = 32`, East `Z` sweep at `X = 32`, West `Z` sweep at `X = -32` (endpoints ±32), keeping `SafeRadius = 18` clear and inside ±50 walls, `Obstacles`, `CanCollide = false`, `CanTouch = true`, `SafeRadius = 18`, `HitDebounceSeconds = 1.5`, `RespawnPosition = (0,4,0)`; HUD `PanelPosition = UDim2.new(0, 16, 0, 72)` with `IgnoreGuiInset = false`; walls `SmoothPlastic (28,34,52)`, 0.6 trim, floor `(68,82,112)` reflectance 0.08, lighting `18.7 / 2.8 / (95,110,145) / (80,95,130)`, bloom `0.2 / 12 / 2.0`; menu camera `(0,58,44) → (6,58,40)` look at `(0,0,5)`, `PanelHeight = 520`, `AutomaticSize = None`, fixed `ActionSlot`. Valid Roblox API properties only; UTF-8 without BOM; `default.project.json` unchanged; `CoreSpawner.luau` behavior unchanged.
**Scale/Scope**: Modified: `GameConfig.luau`, `DepositZone.luau`, `Environment.luau`, `init.server.luau`, `MainMenu.client.luau`. New: `Upgrades.luau`, `SecurityLasers.luau`, `Hud.client.luau`. Unchanged: `CoreSpawner.luau`, `default.project.json`.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Plan Evidence |
|-----------|--------|---------------|
| I. Luau Strict Mode | PASS | All new and modified `.luau` files use `--!strict`; config blocks, carry/upgrade state tables, pad/laser helpers, and client HUD/menu locals are explicitly typed. |
| II. Rojo Synced Project Structure | PASS | New server modules live under `src/server` → `ServerScriptService.Server`; new HUD under `src/client` → `StarterPlayer.StarterPlayerScripts.Client`; `default.project.json` unchanged. |
| III. Server-Authoritative Economy | PASS | Cash deduction, upgrades, carry reset, and laser penalties are server-side in `DepositZone`/`Upgrades`/`SecurityLasers`; client HUD/menu only read replicated values and render UI. No remotes trust client state. |
| IV. Centralized Game Config | PASS | All tuning (carry speeds, upgrade costs/levels/positions, laser geometry/sweep/safe radius/debounce/respawn, environment/menu values) lives in typed `GameConfig` blocks; modules only read config. |
| V. Roblox Studio MCP Best Practices | PASS | Documented API members only (`ProximityPrompt`, `BillboardGui`, `TweenService`, `StarterGui:SetCoreGuiEnabled`, `PhysicsService`, `UIStroke`/`UICorner`/`UIGradient`); idempotent get-or-create setup, fixed instance counts, no heavy per-frame work, connections/tweens cleaned up. No Roblox Studio instance is connected; verification uses static audits, Rojo build, and manual Studio checks. |

**Post-Phase 1 re-check**: PASS — this plan keeps strict mode, Rojo mappings, server authority, config centralization, valid API usage, and encoding/no-BOM gates. Complexity Tracking remains empty.

## Implementation Approach

### 1. Extend typed config in `src/shared/GameConfig.luau`

Preserve `StartingCash`, `Rarities` rewards (10/35/100), `Core.Spawn.SpawnRadiusStuds = 50`, `Core.Carry.MaxBagSize = 5`, `Core.DepositZone`, and existing collision-group names.

- **`GameConfig.Core.Carry`**: add `BaseWalkSpeed = 16`, `WeightPenaltyPerCore = 1.0`, `MinWalkSpeed = 9`; keep `MaxBagSize = 5`.
- **`GameConfig.Upgrades`** (new typed block):
  - `BagUpgradePad`: `Name = "BagUpgradePad"`, `Position = Vector3.new(-7, 0.15, 8)`, `Size`, `Color`, `Material = Enum.Material.Neon`, `BaseCost = 100`, `CostStep = 50`, `LevelValues = { 8, 12 }`.
  - `SpeedUpgradePad`: `Name = "SpeedUpgradePad"`, `Position = Vector3.new(7, 0.15, 8)`, `Size`, `Color`, `Material = Enum.Material.Neon`, `BaseCost = 75`, `CostStep = 50`, `SpeedBonusPerLevel = 4`, `MaxBaseWalkSpeed = 32`.
  - Shared prompt/label/debounce keys: `PromptActionText`, `PromptMaxActivationDistance`, `DebounceSeconds`, `LabelOffsetY`, `LabelBoardSize`, label colors/text format strings. Cost for next level is `BaseCost + CostStep * currentLevel` (bag: 100 then 150; speed: 75, 125, 175, 225).
- **`GameConfig.SecurityLasers`** (new typed block): `FolderName = "SecurityLasers"`, `BeamCount = 4`, `BeamSize = Vector3.new(1.2, 6, 1.2)`, `BeamCenterY = 3`, `BeamColor`, `BeamMaterial = Enum.Material.Neon`, `CollisionGroup = "Obstacles"`, `CanCollide = false`, `CanTouch = true`, `SafeRadius = 18`, `HitDebounceSeconds = 1.5`, `RespawnPosition = Vector3.new(0, 4, 0)`, `SweepSeconds`, and four symmetric beam path entries (`Name`, `StartPosition`, `EndPosition`) inside the ±50 walls and at least `SafeRadius = 18` from both spawn `(0,0,0)` and `DepositZone` `(0,0,8)`: North at `Z = -32` (`X` from -32 to 32), South at `Z = 32` (`X` from -32 to 32), East at `X = 32` (`Z` from -32 to 32), and West at `X = -32` (`Z` from -32 to 32), all `Y = 3`.
- **`GameConfig.Environment`**:
  - `Lighting`: `ClockTime = 18.7`, `Brightness = 2.8`, `Ambient = Color3.fromRGB(95, 110, 145)`, `OutdoorAmbient = Color3.fromRGB(80, 95, 130)`.
  - `Bloom`: `Enabled = true`, `Intensity = 0.2`, `Size = 12`, `Threshold = 2.0`.
  - `Baseplate`: `Color = Color3.fromRGB(68, 82, 112)`, `Material = Enum.Material.SmoothPlastic`, `Reflectance = 0.08`; fallback fields kept.
  - `ArenaPerimeter`: `WallMaterial = Enum.Material.SmoothPlastic`, `WallColor = Color3.fromRGB(28, 34, 52)`, plus `TrimHeight = 0.6`, `TrimThickness = 0.2`, `TrimOffset = 0.1`, `TrimMaterial = Enum.Material.Neon`, `TrimColorCyan = Color3.fromRGB(0, 220, 255)`, `TrimColorMagenta = Color3.fromRGB(255, 0, 200)`. Keep `HalfExtent = 50`, `WallHeight = 16`, `WallThickness = 2`, barriers `16×4` at `Y = 8`.
- **`GameConfig.Menu`**:
  - Camera: `StartPosition = Vector3.new(0, 58, 44)`, `EndPosition = Vector3.new(6, 58, 40)`, `LookAt = Vector3.new(0, 0, 5)`, `SwaySeconds = 6`.
  - Layout/chat: `PanelHeight = 520`, `ActionSlotHeight = 56`, `ShowTopBar = true`; keep `LoadingDurationSeconds = 1.75`, `FadeOutSeconds = 0.35`, loading gate, and movement-lock fields.
  - `Style`: add white bold primary text color, dark text-outline color/thickness, secondary pill corner radius (`UDim.new(1, 0)`), secondary cyan/slate stroke color/transparency, top-bar/vignette color and transparency, and bar/button swap tween durations. Preserve existing palette entries.

### 2. State ownership in `src/server/DepositZone.luau`

Extend per-player carry state to own capacity and speed, keeping banking rewards and `depositCarriedCores` semantics intact:

- Extend `CarryState` with `MaxBagSize` (default `GameConfig.Core.Carry.MaxBagSize`) and `SpeedBonus` (default `0`).
- Maintain `leaderstats.MaxBagSize` as an `IntValue` synced from state (ensure on join/character, update on `setMaxBagSize`), alongside `BagCount` and `Cash`.
- Public helpers: `getMaxBagSize(player)`, `setMaxBagSize(player, value)`, `getSpeedBonus(player)`, `setSpeedBonus(player, bonus)`, `updateWalkSpeed(player)` and `resetCarriedCores(player)`.
  - `updateWalkSpeed(player)` computes `math.max(MinWalkSpeed, BaseWalkSpeed + SpeedBonus - WeightPenaltyPerCore * Count)` and writes `Humanoid.WalkSpeed` when the character has a `Humanoid`.
  - `resetCarriedCores(player)` zeroes `Count`/`TotalValue`, syncs `BagCount = 0`, calls `updateWalkSpeed`, and never touches `Cash`.
- `addCarriedCore` checks `carry.Count >= getMaxBagSize(player)` (instead of the static base constant), increments count/value, syncs `BagCount`, and calls `updateWalkSpeed`.
- `depositCarriedCores` banks all carried value into `leaderstats.Cash` at preserved rewards, resets carry/bag, and restores normal speed via `updateWalkSpeed` (using `resetCarriedCores` after awarding Cash).
- `CharacterAdded` (wired once per player alongside `PlayerAdded`): resets carried cores (unbanked cores lost on death/respawn), re-ensures `BagCount`/`MaxBagSize`, and applies `updateWalkSpeed` once the humanoid exists. `PlayerRemoving` clears per-player state.
- `Upgrades.luau` uses `setMaxBagSize`/`setSpeedBonus` + `updateWalkSpeed`; `SecurityLasers.luau` calls `resetCarriedCores`; both preserve banked Cash.

### 3. New server modules and wiring

- **`src/server/Upgrades.luau`**:
  - `init()` idempotently get-or-creates `Workspace.Upgrades` and the two anchored neon pad `Part`s at configured positions (Bag at `(-7, 0.15, 8)`, Speed at `(7, 0.15, 8)`), each with one `ProximityPrompt` and one overhead `BillboardGui`/`TextLabel` showing name, current level, and next cost or `MAXED`.
  - Server-private per-player level tables (`BagLevel`, `SpeedLevel`) keyed by `Player`, cleaned on `PlayerRemoving`. Bag max level = `#LevelValues` (2); speed max level = `math.floor((MaxBaseWalkSpeed - BaseWalkSpeed) / SpeedBonusPerLevel)` (4).
  - `Prompt.Triggered` handler: per-player debounce token/time (`DebounceSeconds`), re-check Cash `IntValue` and max level synchronously; reject insufficient Cash/maxed with non-blocking label feedback and no deduction; on success deduct cost exactly once, increment level, apply bag capacity or `speedBonus` (base capped at `MaxBaseWalkSpeed`), call `DepositZone:updateWalkSpeed(player)`, and refresh all labels.
- **`src/server/SecurityLasers.luau`**:
  - `init()` idempotently get-or-creates `Workspace.SecurityLasers` with exactly four symmetric anchored `Part` beams (`1.2×6×1.2`, `Y = 3`, red `Neon`, `CollisionGroup = "Obstacles"`, `CanCollide = false`, `CanTouch = true`, `CanQuery = false`), arranged symmetrically on the four arena sides: North sweeping `X` at `Z = -32`, South sweeping `X` at `Z = 32`, East sweeping `Z` at `X = 32`, West sweeping `Z` at `X = -32`.
  - Each beam runs one reversing loop `TweenService` tween between configured endpoints (`SweepSeconds`, Sine InOut, reverse, infinite); names/paths avoid spawn `(0,0,0)` and DepositZone `(0,0,8)` within `SafeRadius = 18`. Repeated init reuses parts/connections/tweens without duplicates.
  - `Touched` handler resolves a player character, enforces per-player `HitDebounceSeconds` (`1.5s`) debounce (cleaned on `PlayerRemoving`), calls `DepositZone:resetCarriedCores(player)`, moves the character to `RespawnPosition = Vector3.new(0, 4, 0)` and zeroes velocity; `leaderstats.Cash` is never modified. Empty-bag hits still return to spawn with the same debounce.
- **`src/server/init.server.luau`**: add `local Upgrades = require(script:WaitForChild("Upgrades"))` and `local SecurityLasers = require(script:WaitForChild("SecurityLasers"))`; initialize in order `CoreSpawner:init()`, `DepositZone:init()`, `Environment:init()`, `Upgrades:init()`, `SecurityLasers:init()`. Keep existing player join leaderstats/loop/task logic and never use `script.Parent`.

### 4. Arena polish in `src/server/Environment.luau`

Keep collision-group registration, character assignment, fail-safe barriers, and get-or-create helpers; update perimeter/lighting/floor:

- **Walls**: `WallMaterial = SmoothPlastic`, `Color = (28, 34, 52)`, 16 tall, inner faces at ±50, `Walls` group, collidable. North/south retain full span `2 * (HalfExtent + WallThickness)`; east/west are shortened to `2 * HalfExtent` (spanning z `-50..50`), so they butt against north/south inner faces with zero overlapping coplanar volume/flicker.
- **Trim**: add four owned parts (`TrimNorth`, `TrimSouth`, `TrimEast`, `TrimWest`) to the existing `OWNED_PERIMETER_PARTS` set; `0.6` tall, `0.2` thick, `Neon`, cyan north/south and magenta east/west, offset `0.1` stud from the wall inner face, `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`. Reuse/prune so repeated init converges with no duplicates.
- **Barriers**: unchanged four invisible 16×4 anchored non-query/non-touch shadowless collidable `Walls`-group parts at `Y = 8`.
- **Lighting/effects**: apply `ClockTime = 18.7`, `Brightness = 2.8`, ambient/outdoor ambient; get-or-create `NeonBloom` with `0.2 / 12 / 2.0`; keep `NeonAtmosphere`/`NeonColorCorrection` tuning from feature 005.
- **Floor/spawn**: apply `SmoothPlastic (68, 82, 112)` with `Reflectance = 0.08` to existing/fallback `Baseplate`; keep `SpawnLocation` styling consistent.

### 5. Client HUD and menu

- **`src/client/Hud.client.luau`** (new):
  - Get-or-create one `playerGui.HudGui` (`ScreenGui`, `ResetOnSpawn = false`, `IgnoreGuiInset = false`) with a compact dark-glass panel positioned below Roblox's top-left CoreGui icons (`PanelPosition = UDim2.new(0, 16, 0, 72)`) matching menu palette and two `TextLabel`s: `CASH: $X` and `BAG: X/Y`.
  - Event-driven only: resolve `leaderstats.Cash`, `BagCount`, `MaxBagSize` when present and via child/value change connections (including late `MaxBagSize` arrival); fall back to `CASH: $0`, `BAG: 0/5` from `GameConfig.Core.Carry.MaxBagSize` before/without them; keep both labels visibly rendered and refresh when the HUD appears after `ENTER HEIST`. Never error on missing objects or duplicate across respawns.
  - Visibility: hidden while `MainMenuGui` exists/is enabled; listen to `playerGui` child added/removed and menu `Enabled`/destroy to show after handoff and hide if menu reopens.
- **`src/client/MainMenu.client.luau`** (modified):
  - Camera uses higher center-framing config `(0,58,44) → (6,58,40)` look at `(0,0,5)` with existing reversing sway.
  - Panel: `Size = UDim2.new(0.52, 0, 0, PanelHeight)`, `AutomaticSize = Enum.AutomaticSize.None`, centered; keep glass gradient/stroke/corner/padding/vertical layout. Insert a fixed-height `ActionSlot` `Frame` holding the loading track and the `ENTER HEIST` button anchored/centered in the same box, so swapping never changes panel layout.
  - Loading phase: only title, tagline, status label, and loading bar visible; secondary row and toast hidden. At `VAULT UNLOCKED`/100% (`loadingComplete`), fade/collapse the loading bar (`Size`/transparency tween) and fade in the `ENTER HEIST` button in the `ActionSlot` with existing pulse/hover/guard behavior; then fade in secondary buttons.
  - CTA styling: bold white text with subtle dark text `UIStroke` over existing cyan-to-blue gradient, border glow, hover stroke, and `UIScale` pulse.
  - Secondary buttons: dark translucent fill, pill `UICorner` (`UDim.new(1, 0)`), subtle cyan/slate `UIStroke`, horizontal `UIListLayout` with even spacing, preserving non-blocking `"Coming Soon"` toast and `toastToken` guard.
  - Add dark translucent top bar/vignette beneath the panel without obscuring the arena. Hide CoreGui Chat via `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)` (pcall) while open and restore `true` idempotently on `ENTER HEIST`, cleanup/destroy, and player `Destroying`/leave; only Chat is toggled.
  - Preserve `ResetOnSpawn = false`, loading gate, single-transition guard, movement lock, fade-out, immediate `Custom` camera handoff, respawn handling, and idempotent cleanup; after handoff server speed rules (base + upgrades − carry) remain authoritative.
  - On `ENTER HEIST` and on close/cleanup, stop any menu camera override loop/tween immediately, set `camera.CameraType = Enum.CameraType.Custom`, and set `camera.CameraSubject` to the player's `Humanoid` (resolving `player.Character` directly or safely connecting `player.CharacterAdded` until the humanoid is available).

### 6. Verification approach

- **Static API audit**: verify only valid Roblox properties/events (`ProximityPrompt`, `BillboardGui`, `TweenService`, `StarterGui:SetCoreGuiEnabled`, `PhysicsService` collision APIs, UI classes) and no hardcoded gameplay tuning outside `GameConfig`.
- **Forbidden/regression checks**: zero `script.Parent` in server modules; rewards still 10/35/100; spawn radius 50; base `MaxBagSize = 5`; collision groups `Characters`/`Walls`/`Obstacles`; four barriers 16×4 at `Y = 8`; `CoreSpawner.luau` and `default.project.json` unchanged; feature 005 behaviors preserved.
- **Encoding/build**: strict UTF-8 without BOM for every `.luau` under `src/`; `--!strict` on each; Rojo 7.8.0 build succeeds.
- **Manual Studio checks**: speed formula `max(9, 16 + 4×speedLevel − 1.0×BagCount)` across pickups/deposit/upgrades/laser/respawn; upgrade costs, debounce, limits, labels; 4 symmetric sweeping beams on the four arena sides (North `Z = -32`, South `Z = 32`, East `X = 32`, West `X = -32`, `Y = 3`, endpoints ±32) keeping `SafeRadius = 18` clear and inside ±50 walls outside safe radii with hit debounce and untouched Cash; HUD defaults/live updates/both labels visible after `ENTER HEIST` at `UDim2.new(0, 16, 0, 72)` with `IgnoreGuiInset = false`/hidden during menu; menu fixed height/bar→button swap/pill buttons/chat restore/camera framing and `ENTER HEIST`/close restoration to `CameraType.Custom` with `CameraSubject` = player's `Humanoid`; corner flicker-free views and containment.

## Project Structure

### Documentation (this feature)

```text
specs/006-arena-risk-upgrades/
├── plan.md              # This file (only artifact requested)
├── spec.md              # Feature specification
└── checklists/
    └── requirements.md  # Existing checklist
```

### Source Code (repository root)

```text
src/
├── client/
│   ├── Hud.client.luau              # New: event-driven CASH/BAG dark-glass HUD
│   └── MainMenu.client.luau         # Modified: camera, fixed panel/ActionSlot, CTA/pills, chat visibility
├── server/
│   ├── CoreSpawner.luau             # Unchanged: core spawn/prompt/collection loop
│   ├── DepositZone.luau             # Modified: owns MaxBagSize, speedBonus, updateWalkSpeed, resetCarriedCores
│   ├── Environment.luau             # Modified: zero-overlap walls, Neon trim, floor/lighting/bloom polish
│   ├── SecurityLasers.luau          # New: 4 symmetric tweened red Neon beams + debounced hit penalty
│   ├── Upgrades.luau                # New: 2 debounced upgrade pads + overhead labels
│   └── init.server.luau             # Modified: WaitForChild requires + init calls
└── shared/
    └── GameConfig.luau              # Modified: Carry, Upgrades, SecurityLasers, Environment, Menu config
```

**Structure Decision**: Keep the existing single Rojo-synced layout with no `default.project.json` change. `DepositZone` remains the single owner of per-player carry/capacity/speed state; `Upgrades` and `SecurityLasers` are thin server modules wired through `init.server.luau`; `Hud.client.luau` is a separate client script; world polish stays in `Environment.luau`; all tunables live in `GameConfig.luau`. `CoreSpawner.luau` and the four invisible barriers remain intact.

## Complexity Tracking

No constitution violations; no complexity exceptions required.
