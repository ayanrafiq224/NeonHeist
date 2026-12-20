# Tasks: Arena Risk Progression, HUD & Loading Menu Upgrade

**Input**: `specs/006-arena-risk-upgrades/plan.md` and `specs/006-arena-risk-upgrades/spec.md`
**Tests**: No automated test framework exists and none was requested; validation is manual Studio checks plus the static/encoding/build checks in the final phase.

**Organization**: Ordered by user story so each increment is independently testable. `CoreSpawner.luau` and `default.project.json` stay unchanged.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Different files, can run in parallel
- **[Story]**: US1–US6 for user story phases; omitted for setup/foundational/verification
- Every task names its exact file path(s)

## Phase 1: Setup

- [ ] T001 Verify branch `006-arena-risk-upgrades` and read `src/shared/GameConfig.luau`, `src/server/Environment.luau`, `src/server/DepositZone.luau`, `src/server/init.server.luau`, `src/client/MainMenu.client.luau`, and `default.project.json`; confirm feature 005 world/menu changes are present and record baseline SHA-256 hashes of `src/server/CoreSpawner.luau` and `default.project.json`. No edits.

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Put all typed tunables in `src/shared/GameConfig.luau` so every module reads config only.

- [ ] T002 Extend `src/shared/GameConfig.luau` (keep `--!strict`, preserve `StartingCash`, rarity rewards 10/35/100, `Core.Spawn.SpawnRadiusStuds = 50`, `Core.Carry.MaxBagSize = 5`, collision group names):
  - `Core.Carry`: add `BaseWalkSpeed = 16`, `WeightPenaltyPerCore = 1.0`, `MinWalkSpeed = 9` (keep `MaxBagSize = 5`).
  - New typed `GameConfig.Upgrades`: `BagUpgradePad` (`Name = "BagUpgradePad"`, `Position = Vector3.new(-7, 0.15, 8)`, size/color/Neon material, `BaseCost = 100`, `CostStep = 50`, `LevelValues = { 8, 12 }`); `SpeedUpgradePad` (`Name = "SpeedUpgradePad"`, `Position = Vector3.new(7, 0.15, 8)`, size/color/Neon material, `BaseCost = 75`, `CostStep = 50`, `SpeedBonusPerLevel = 4`, `MaxBaseWalkSpeed = 32`); shared prompt/label/debounce keys (`PromptActionText`, `PromptMaxActivationDistance`, `DebounceSeconds`, label offset/size/colors/text formats). Next cost = `BaseCost + CostStep * currentLevel`.
  - New typed `GameConfig.SecurityLasers`: `FolderName = "SecurityLasers"`, `BeamCount = 4`, `BeamSize = Vector3.new(1.2, 6, 1.2)`, `BeamCenterY = 3`, red `Neon` color/material, `CollisionGroup = "Obstacles"`, `CanCollide = false`, `CanTouch = true`, `SafeRadius = 18`, `HitDebounceSeconds = 1.5`, `RespawnPosition = Vector3.new(0, 4, 0)`, `SweepSeconds`, and four symmetric beam path entries on the four arena sides inside ±50 and at least `SafeRadius = 18` from spawn `(0,0,0)` and DepositZone `(0,0,8)` — North sweeping `X` at `Z = -32`, South sweeping `X` at `Z = 32`, East sweeping `Z` at `X = 32`, West sweeping `Z` at `X = -32`, all `Y = 3` with endpoints ±32.
  - `Environment`: `Lighting` (`ClockTime = 18.7`, `Brightness = 2.8`, `Ambient = Color3.fromRGB(95, 110, 145)`, `OutdoorAmbient = Color3.fromRGB(80, 95, 130)`); `Bloom` (`Enabled = true`, `Intensity = 0.2`, `Size = 12`, `Threshold = 2.0`); `Baseplate` (`Color = Color3.fromRGB(68, 82, 112)`, `Material = Enum.Material.SmoothPlastic`, `Reflectance = 0.08`, keep fallbacks); `ArenaPerimeter` (`WallMaterial = Enum.Material.SmoothPlastic`, `WallColor = Color3.fromRGB(28, 34, 52)`, add `TrimHeight = 0.6`, `TrimThickness = 0.2`, `TrimOffset = 0.1`, `TrimMaterial = Enum.Material.Neon`, `TrimColorCyan = Color3.fromRGB(0, 220, 255)`, `TrimColorMagenta = Color3.fromRGB(255, 0, 200)`; keep `HalfExtent = 50`, `WallHeight = 16`, `WallThickness = 2`, barriers `16×4` at `Y = 8`).
  - New typed `GameConfig.Hud`: dark-glass palette/layout/text format fields (`CASH: $%d`, `BAG: %d/%d`, default bag 5) used by `Hud.client.luau`.
- [ ] T003 Extend `src/shared/GameConfig.luau` `Menu` config (same file as T002, run after it; keep `--!strict`):
  - `Camera`: `StartPosition = Vector3.new(0, 58, 44)`, `EndPosition = Vector3.new(6, 58, 40)`, `LookAt = Vector3.new(0, 0, 5)`, `SwaySeconds = 6`.
  - Add `PanelHeight = 520`, `ActionSlotHeight = 56`, `ShowTopBar = true`; keep `LoadingDurationSeconds = 1.75`, `FadeOutSeconds = 0.35`, loading gate, and movement-lock fields.
  - Extend `Style` with white bold CTA text color, dark text-outline color/thickness, secondary pill corner radius (`UDim.new(1, 0)`), secondary cyan/slate stroke color/transparency, top-bar/vignette color/transparency, and bar/button swap tween durations; preserve existing palette entries.

**Checkpoint**: All typed config blocks compile and cover every tunable below; user stories can proceed.

## Phase 3: User Story 1 - Clean Arena Corners, Cyber Walls & Twilight Scene (Priority: P1)

**Goal**: Zero-overlap dark cyber walls with offset Neon trim, brighter slate floor, twilight lighting, and `NeonBloom 0.2/12/2.0`.
**Independent Test**: Orbit all corners with no flicker; inspect walls/trim/floor/lighting/bloom; confirm collision groups, `Walls` membership, and four invisible 16×4 barriers still contain players.

- [ ] T004 [US1] Update `configureArenaPerimeter()` in `src/server/Environment.luau`: keep `Workspace.ArenaPerimeter` get-or-create/pruning idempotent; set walls to `WallMaterial`/`WallColor` (dark `SmoothPlastic (28,34,52)`), 16 tall, inner faces at ±50, `Walls` group, collidable, `CanQuery = true`, `CanTouch = false`; keep north/south span `2 * (HalfExtent + WallThickness)` and shorten east/west to `Size = Vector3.new(WallThickness, WallHeight, 2 * HalfExtent)` so they butt against north/south inner faces with zero coplanar overlap; add owned trim parts `TrimNorth`/`TrimSouth`/`TrimEast`/`TrimWest` to the owned-name set (`0.6` tall, `0.2` thick, `Neon`, cyan north/south, magenta east/west, offset `0.1` from inner wall face, anchored, non-colliding, non-touch, non-query), reusing/pruning on repeated init; leave the four invisible 16×4 barriers and collision-group/character hooks unchanged.
- [ ] T005 [US1] Update `configureLighting()`, `configureBaseplate()`, and `configureSpawnLocation()` in `src/server/Environment.luau` (same file, after T004): apply `Lighting` twilight values (18.7 / 2.8 / (95,110,145) / (80,95,130)), `NeonBloom` (`0.2 / 12 / 2.0`), keep `NeonAtmosphere`/`NeonColorCorrection` from 005; apply `SmoothPlastic (68,82,112)` `Reflectance = 0.08` to existing/fallback `Baseplate` without moving/resizing; keep `SpawnLocation` restyle and decal hiding.

**Checkpoint**: US1 visual/containment polish is complete and testable.

## Phase 4: User Story 2 - Carry Weight Risk & Reliable Deposit (Priority: P2)

**Goal**: Per-player capacity/speed state in `DepositZone` with weight penalty, speed restore on deposit/respawn, and banked Cash untouched.
**Independent Test**: Collect 1–5 cores at base speed 16 (15, 14, 13, 12, 11) with minimum speed 9; deposit banks 10/35/100, resets `BagCount = 0`, restores speed; respawn clears bag and restores normal speed (base + upgrades); Cash never decreases.

- [ ] T006 [US2] Extend `src/server/DepositZone.luau` state/helpers (`--!strict`): extend `CarryState` with `MaxBagSize` (default `GameConfig.Core.Carry.MaxBagSize`) and `SpeedBonus` (default 0); maintain `leaderstats.MaxBagSize` `IntValue` synced from state alongside `BagCount`/`Cash`; add public `getMaxBagSize(player)`, `setMaxBagSize(player, value)`, `getSpeedBonus(player)`, `setSpeedBonus(player, bonus)`, `updateWalkSpeed(player)` computing `math.max(MinWalkSpeed, BaseWalkSpeed + SpeedBonus - WeightPenaltyPerCore * Count)` and writing `Humanoid.WalkSpeed` when present, and `resetCarriedCores(player)` zeroing count/value, syncing `BagCount = 0`, calling `updateWalkSpeed`, and never touching `Cash`.
- [ ] T007 [US2] Integrate the new state in `src/server/DepositZone.luau` (same file, after T006): `addCarriedCore` uses `getMaxBagSize(player)` for capacity and calls `updateWalkSpeed`; `depositCarriedCores` preserves rewards 10/35/100, banks into `leaderstats.Cash`, resets carry/bag, and restores normal speed; initialize defaults for existing/new players, clean state on `PlayerRemoving`, and add a once-per-player `CharacterAdded` handler that resets carried cores and applies `updateWalkSpeed` once the humanoid exists (unbanked cores lost on respawn, Cash preserved). Confirm `Workspace.DepositZone` auto-create/Touched banking behavior is preserved.

**Checkpoint**: US2 carry/deposit/speed rules work independently of upgrades and lasers.

## Phase 5: User Story 3 - Upgrade Pads Near Deposit Zone (Priority: P3)

**Goal**: Two idempotent neon upgrade pads with debounced `ProximityPrompt`, server-authoritative Cash deduction, and live overhead `BillboardGui` labels.
**Independent Test**: Buy bag upgrades 5→8→12 at 100 then 150; buy speed levels +4 up to base 32 at 75/125/175/225; insufficient Cash/maxed/rapid triggers never double-charge or change state; labels update; repeated init creates no duplicates.

- [ ] T008 [P] [US3] Create `src/server/Upgrades.luau` (`--!strict`): `init()` idempotently get-or-creates `Workspace.Upgrades` with `BagUpgradePad` at `(-7, 0.15, 8)` and `SpeedUpgradePad` at `(7, 0.15, 8)` from `GameConfig.Upgrades` (anchored Neon pad parts, one `ProximityPrompt` each, one overhead `BillboardGui`/`TextLabel` each showing name, level, next cost or `MAXED`); keep per-player level tables cleaned on `PlayerRemoving`; on `ProximityPrompt.Triggered(player)` enforce per-player `DebounceSeconds`, check max level (bag 2 levels; speed derived from `MaxBaseWalkSpeed`/`SpeedBonusPerLevel` = 4) and server-side `leaderstats.Cash` synchronously, reject with non-blocking label feedback and no deduction when ineligible, otherwise deduct `BaseCost + CostStep * currentLevel` once, increment level, call `DepositZone:setMaxBagSize` or `DepositZone:setSpeedBonus` (cap 32) plus `DepositZone:updateWalkSpeed(player)`, and refresh labels. Repeated init must not duplicate pads/prompts/connections.

**Checkpoint**: US3 pads and labels work with `DepositZone` state.

## Phase 6: User Story 4 - Moving Neon Security Lasers (Priority: P4)

**Goal**: Four symmetric smoothly swept red Neon beams with debounced hit penalty that clears unbanked cores, restores speed, and respawns the player without touching Cash.
**Independent Test**: Inspect 4 symmetric beams on the four arena sides (North `Z = -32`, South `Z = 32`, East `X = 32`, West `X = -32`, `Y = 3`, endpoints ±32) in `Obstacles`, `CanCollide = false`, `CanTouch = true`, keeping `SafeRadius = 18` clear and inside ±50 walls outside spawn/deposit safe radii; observe smooth reversing sweeps; hit with/without cores: `BagCount = 0`, normal speed restored, player at `(0,4,0)`, Cash unchanged, 1.5s debounce blocks repeat hits; repeated init no duplicates.

- [ ] T009 [P] [US4] Create `src/server/SecurityLasers.luau` (`--!strict`): `init()` idempotently get-or-creates `Workspace.SecurityLasers` with exactly 4 symmetric anchored red `Neon` beam parts (`1.2×6×1.2`, `Y = 3`, `CollisionGroup = "Obstacles"`, `CanCollide = false`, `CanTouch = true`, `CanQuery = false`), arranged symmetrically on the four arena sides: North sweeping `X` at `Z = -32`, South sweeping `X` at `Z = 32`, East sweeping `Z` at `X = 32`, West sweeping `Z` at `X = -32` (`Y = 3`, endpoints ±32); run one reversing loop `TweenService` tween per beam between config path endpoints (`SweepSeconds`, Sine InOut, reverse, infinite), keeping all endpoints inside the ±50 walls and at least `SafeRadius = 18` from spawn `(0,0,0)` and DepositZone `(0,0,8)`; connect `Touched` once to resolve player characters, enforce per-player `HitDebounceSeconds = 1.5` (cleaned on `PlayerRemoving`), call `DepositZone:resetCarriedCores(player)`, move character to `RespawnPosition = Vector3.new(0, 4, 0)` and zero velocity, never modify `leaderstats.Cash` (even on empty bag).
- [ ] T010 [US4] Update `src/server/init.server.luau`: add `local Upgrades = require(script:WaitForChild("Upgrades"))` and `local SecurityLasers = require(script:WaitForChild("SecurityLasers"))`; call `Upgrades:init()` and `SecurityLasers:init()` after `DepositZone:init()` / `Environment:init()`; keep existing player join leaderstats and spawn loop behavior; ensure zero `script.Parent` usage.

**Checkpoint**: US3 and US4 are wired and live in the server loop.

## Phase 7: User Story 5 - Minimal Live HUD (Priority: P5)

**Goal**: Compact dark-glass HUD with live `CASH: $X` and `BAG: X/Y`, hidden during the main menu and persistent across respawns.
**Independent Test**: HUD hidden while `MainMenuGui` is open; after `ENTER HEIST` shows `CASH: $0`/`BAG: 0/5` safely before leaderstats exist; updates on pickup/deposit/laser/bag upgrade/MaxBagSize changes; respawns do not duplicate it.

- [ ] T011 [P] [US5] Create `src/client/Hud.client.luau` (`--!strict`): get-or-create one `playerGui.HudGui` (`ScreenGui`, `ResetOnSpawn = false`, `IgnoreGuiInset = false`) with compact dark-glass panel positioned below Roblox's top-left CoreGui icons (`PanelPosition = UDim2.new(0, 16, 0, 72)`) styled from `GameConfig.Hud` and visible `TextLabel`s `CASH: $X` and `BAG: X/Y`; bind event-driven only from `leaderstats.Cash`, `BagCount`, and `MaxBagSize` `ValueChanged`/descendant-added events (binding late `MaxBagSize` arrivals) with `GameConfig.Core.Carry.MaxBagSize` fallback when `MaxBagSize` is missing and safe defaults (`CASH: $0`, `BAG: 0/5`); refresh live when shown after `ENTER HEIST`, hide while `MainMenuGui` exists/enabled, using `playerGui` child/visibility events; no duplicates and no per-frame loops.

**Checkpoint**: US5 HUD reflects `DepositZone`/leaderstats live.

## Phase 8: User Story 6 - Refined Opening Menu & Loading Sequence (Priority: P6)

**Goal**: Higher arena-center camera, fixed-height panel with stable `ActionSlot`, loading bar→`ENTER HEIST` swap, bold white CTA with dark outline, pill secondary buttons, top bar/vignette, and CoreGui Chat hide/restore.
**Independent Test**: Camera frames arena center with sway; panel height stays 520 through loading/ready; only title/tagline/status/bar visible while loading; `VAULT UNLOCKED` fades/collapses bar and fades in `ENTER HEIST` in place; pill Shop/Codes/Settings fade in afterward with Coming Soon toast; chat hidden while menu open and restored on `ENTER HEIST`/cleanup/leave; camera override loop/tween stopped on `ENTER HEIST`/close/cleanup with `CameraType.Custom` and `CameraSubject` = player `Humanoid` restored; existing timing/handoff/respawn guards unchanged.

- [ ] T012 [P] [US6] Update `src/client/MainMenu.client.luau` (`--!strict`): apply higher center-framing camera config; set panel `Size = UDim2.new(0.52, 0, 0, GameConfig.Menu.PanelHeight)` with `AutomaticSize = Enum.AutomaticSize.None`; add fixed-height `ActionSlot` `Frame` holding both the loading track and `ENTER HEIST` button in the same space; keep only title, tagline, status label, and loading bar visible during loading (hide secondary row/toast); on `VAULT UNLOCKED`/loading completion fade/collapse the bar and fade in the button in the `ActionSlot` without layout jump; style button text bold white with dark `UIStroke` (text contextual) over existing cyan-to-blue gradient/border glow/hover/scale pulse; preserve loading timing, camera sway, `ResetOnSpawn = false`, movement lock, single-transition guard, fade-out, and `Custom` camera handoff; on `ENTER HEIST`/close/cleanup immediately disconnect/stop any menu camera override loop/tween and restore `camera.CameraType = Enum.CameraType.Custom` with `camera.CameraSubject` set to the player's `Humanoid` (safely handling `player.Character` or `player.CharacterAdded`).
- [ ] T013 [US6] Update `src/client/MainMenu.client.luau` (same file, after T012): reveal Shop/Codes/Settings only after loading completes; style them as dark translucent pill buttons (`UICorner` `UDim.new(1, 0)`, subtle cyan/slate `UIStroke`, horizontal `UIListLayout` even spacing) preserving `showComingSoon()`/`toastToken`; add dark translucent top bar/vignette behind the panel; hide CoreGui Chat with `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)` (pcall) while open and restore `true` idempotently on `ENTER HEIST`, cleanup/destroy, and player `Destroying`; keep all tweens/connections cleaned up and do not touch other CoreGui types.

**Checkpoint**: US6 menu works with preserved 005 behavior; full feature is implemented.

## Phase 9: Verification

- [ ] T014 Run `--!strict` and UTF-8 no-BOM check across every `.luau` file under `src/`: each starts with `--!strict`, decodes strictly as UTF-8, and has no `EF BB BF` prefix.
- [ ] T015 Run Roblox API audit across all modified/new `.luau` files: confirm only valid properties/events (`ProximityPrompt`, `BillboardGui`, `TweenService`, `PhysicsService`, `StarterGui:SetCoreGuiEnabled`, `UIStroke`/`UICorner`/`UIGradient`/`UIScale`/`UIListLayout`, `Part`, `Humanoid`) and no hardcoded gameplay tuning outside `GameConfig`.
- [ ] T016 Confirm `require(script:WaitForChild(...))` wiring in `src/server/init.server.luau` and zero `script.Parent` references; confirm collision groups `Characters`/`Walls`/`Obstacles`, four invisible 16×4 barriers, rewards 10/35/100, spawn radius 50, base bag 5, and feature 005 behaviors are intact.
- [ ] T017 Confirm `default.project.json` is unchanged (`DE75656C0A00B0F7E880E58F793DAAE9DDDA527296057B77A8BA9BB09A102A9C`) and `src/server/CoreSpawner.luau` is unchanged (SHA-256 baseline from T001).
- [ ] T018 Run Rojo 7.8.0 build from repo root: `.\rojo.exe --version`, then `.\rojo.exe build default.project.json --output "$env:TEMP\neonheist-006-check.rbxl"`, assert exit code 0 and built scripts include `ServerScriptService.Server.Upgrades`/`SecurityLasers`, `StarterPlayer.StarterPlayerScripts.Client.Hud`/`MainMenu`, then remove the temp file.

## Dependencies & Execution Order

- **Setup/Foundational**: T001 → T002 → T003; blocks all user stories.
- **US1**: T004 → T005 (same file `Environment.luau`).
- **US2**: T006 → T007 (same file `DepositZone.luau`); depends on T002.
- **US3**: T008 (`Upgrades.luau`) depends on T002 and T006–T007.
- **US4**: T009 (`SecurityLasers.luau`) depends on T002 and T006–T007; T010 (`init.server.luau`) depends on T008 and T009.
- **US5**: T011 (`Hud.client.luau`) depends on T002/T003 and T006–T007 for `leaderstats.MaxBagSize` (with `GameConfig.Core.Carry.MaxBagSize` fallback).
- **US6**: T012 → T013 (`MainMenu.client.luau`) depend only on T003.
- **Verification**: T014–T018 depend on all implementation tasks.

### Parallel Opportunities

- After T003: US1 (`Environment.luau`), US6 (`MainMenu.client.luau`), and US5 HUD scaffold (`Hud.client.luau`) touch different files and can run in parallel.
- T008 (`Upgrades.luau`) and T009 (`SecurityLasers.luau`) can run in parallel once T007 is complete.
- T014–T017 verification checks can run in parallel; T018 Rojo build runs last.

## Implementation Strategy

1. Complete T001–T003 (typed config foundation).
2. Deliver US1 (T004–T005) as visual MVP; validate corners/lighting/containment.
3. Deliver US2 (T006–T007) carry/speed/deposit state; then US3/US4 in parallel (T008–T010) and US5 (T011).
4. Deliver US6 (T012–T013) menu polish.
5. Finish with T014–T018 verification and manual Studio checks from the spec's Independent Tests.
