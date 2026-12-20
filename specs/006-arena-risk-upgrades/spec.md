# Feature Specification: Arena Risk Progression, HUD & Loading Menu Upgrade

**Feature Branch**: `006-arena-risk-upgrades`  
**Created**: 2026-12-19  
**Status**: Draft  
**Input**: User description: "Combined visual fix, arena wall polish, and core progression/risk phase for NeonHeist (preserve existing economy rewards 10/35/100, 50-stud spawn radius, base MaxBagSize = 5, collision groups Characters/Walls/Obstacles, and the 4 invisible 16x4 barrier walls): 1. Corner z-fighting fix and sleek cyber walls. 2. Floor clarity and balanced twilight lighting. 3. Carry weight penalty and reliable deposit. 4. Upgrade pads near DepositZone. 5. Moving neon security lasers. 6. Minimal live HUD. 7. Opening menu and loading screen visual upgrade."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Clean Arena Corners, Cyber Walls & Readable Twilight Scene (Priority: P1)

A player joins the arena and sees a crisp, well-lit cyber space: dark sleek perimeter walls that meet cleanly at the corners without flickering when the camera moves, thin glowing cyan and magenta trim accents along those walls, a brighter smooth slate floor, and balanced twilight lighting that keeps the arena readable without blurry glare.

**Why this priority**: The corner flicker, bright slab walls, dark floor, and hazy bloom are the first visual problems a player notices. Fixing the arena shell and lighting establishes the readable stage on which every risk, reward, and HUD element sits, while keeping the arena fully enclosed.

**Independent Test**: Join the arena, orbit and zoom the camera around all four corners and seams, and check the walls, trim strips, floor, spawn surface, lighting, bloom, and containment (sprint/jump at every edge and corner). No color flicker appears at corners; walls are dark with crisp neon trim; the floor and scene are clearly lit; players still cannot leave the 50-stud arena.

**Acceptance Scenarios**:

1. **Given** the arena is loaded, **When** the player rotates or zooms the camera around any corner, **Then** the north/south and east/west walls meet cleanly with zero overlapping coplanar faces and no flickering colors.
2. **Given** the solid perimeter walls, **When** they are inspected, **Then** all four are dark cyber `SmoothPlastic` at RGB(28, 34, 52), collidable, in the `Walls` collision group, and still 16 studs tall with inner faces at ±50 studs.
3. **Given** the wall trim, **When** it is inspected, **Then** thin Neon trim strips (0.6 studs tall) glow cyan on the north/south walls and magenta on the east/west walls, are slightly offset from wall faces so they never z-fight, and are never duplicated when setup runs again.
4. **Given** the arena floor, **When** lighting settles, **Then** the baseplate is SmoothPlastic at RGB(68, 82, 112) with reflectance 0.08, and the spawn surface remains styled to match the arena.
5. **Given** the scene lighting, **When** it is inspected, **Then** clock time is 18.7, brightness is 2.8, ambient is RGB(95, 110, 145), outdoor ambient is RGB(80, 95, 130), and bloom uses intensity 0.2, size 12, threshold 2.0 with clearly reduced glare.
6. **Given** the unchanged fail-safe barriers, **When** a player pushes against any edge or corner, **Then** the four invisible 16-stud-tall, 4-stud-thick barriers still stop every escape attempt.

---

### User Story 2 - Carry Weight Risk & Reliable Deposit (Priority: P2)

A player collects glowing cores into their bag. Each carried core visibly slows them down so a full bag is a real risk. Touching the green DepositZone banks every carried core into Cash, empties the bag, and restores the player's speed to its normal value. Dying or respawning also clears carried weight and returns speed to normal.

**Why this priority**: Carrying cores and deciding when to cash out is the core loop of NeonHeist. The weight penalty creates tension, and reliable banking plus speed restoration makes the risk fair and understandable.

**Independent Test**: With the base bag of 5 and base walk speed of 16, collect cores one at a time and measure walk speed after each pickup; then touch the DepositZone and confirm all cores are banked into Cash, bag count returns to 0, and walk speed returns to base (plus any speed upgrades). Repeat after a respawn.

**Acceptance Scenarios**:

1. **Given** a player has a normal base walk speed of 16 studs/sec and no carried cores, **When** they pick up 1, 2, 3, 4, and 5 cores, **Then** their effective walk speed decreases by 1.0 stud/sec per core (15, 14, 13, 12, 11) and never drops below 9.
2. **Given** a player has speed upgrades, **When** they carry cores, **Then** the penalty is applied on top of their upgraded base speed (for example, base 20 with 1 core moves at 19) with the same minimum of 9.
3. **Given** a player carrying one or more cores touches the DepositZone, **When** the deposit triggers, **Then** every carried core is banked into `leaderstats.Cash` at the preserved rewards (10 / 35 / 100), `BagCount` resets to 0, and walk speed immediately returns to the player's normal speed.
4. **Given** a player carrying cores respawns or dies, **When** their character returns, **Then** their bag is empty (`BagCount = 0`), unbanked cores are lost, and their walk speed is their normal speed (base plus upgrades).
5. **Given** a player has already banked Cash, **When** their carry changes or is reset, **Then** banked Cash is never reduced.

---

### User Story 3 - Upgrade Pads Near the Deposit Zone (Priority: P3)

After banking some Cash, a player walks to two glowing neon pads beside the DepositZone. One pad permanently (for the session) expands their bag capacity from 5 to 8 to 12; the other raises their base walk speed by 4 studs/sec per level up to 32. Overhead labels clearly show each upgrade's name, current level, and next cost, and each purchase happens exactly once per interaction.

**Why this priority**: Upgrades give banked Cash a meaningful purpose and let players push deeper into the arena to carry more or move faster, extending the core loop without changing the base economy rewards.

**Independent Test**: Join with enough Cash, interact with each pad with ProximityPrompt, and verify Cash is deducted exactly once, the upgrade effect applies immediately, overhead labels update to show the new level and next cost, and the purchase is rejected when Cash is insufficient or the upgrade is maxed.

**Acceptance Scenarios**:

1. **Given** the arena initializes, **When** the pads are inspected, **Then** exactly two glowing neon pads exist near `Workspace.DepositZone` (a bag upgrade pad and a speed upgrade pad), each with an overhead label, and repeated initialization does not duplicate them.
2. **Given** a player has at least 100 Cash and their bag is at the base capacity of 5, **When** they trigger the bag upgrade pad, **Then** Cash decreases by the displayed cost (100 for the first level), their maximum bag size becomes 8, and the label updates to the next level with its scaled cost.
3. **Given** a player already bought the first bag upgrade, **When** they trigger the bag pad again with enough Cash, **Then** their maximum bag size becomes 12, the label shows the maximum level with no further purchase available, and further triggers do not deduct Cash.
4. **Given** a player has at least 75 Cash, **When** they trigger the speed upgrade pad, **Then** Cash decreases by the displayed cost (75 for the first level) and their base walk speed increases by 4 studs/sec, up to a maximum base speed of 32, with the label updating to the next cost each level.
5. **Given** a player does not have enough Cash or is at maximum level, **When** they trigger a pad, **Then** no Cash is deducted, the upgrade does not change, and the player receives a clear non-blocking failure message.
6. **Given** a player triggers a pad very rapidly or two triggers arrive at almost the same time, **When** the purchase is processed, **Then** it is debounced so only one purchase is processed per valid interaction.
7. **Given** a player has upgraded their bag or speed, **When** the HUD or deposit logic checks capacity and speed, **Then** the upgraded values are used consistently for carrying, depositing, and movement (including after respawn).

---

### User Story 4 - Moving Neon Security Lasers (Priority: P4)

While crossing the arena to collect cores, a player must dodge four symmetric glowing red Neon security laser beams that sweep smoothly back and forth. Touching an active beam drops all unbanked cores, clears the bag count, restores normal walk speed, and sends the player briefly back to spawn; banked Cash is completely untouched, and a short hit debounce prevents repeated hits.

**Why this priority**: Lasers add active danger to the arena so carrying a full bag is a genuine gamble and positioning matters. The hazard must be fair, readable, and never steal banked Cash.

**Independent Test**: Walk into each of the four sweeping beams while carrying cores and some banked Cash; confirm the beam sweeps smoothly, the carried cores are dropped and bag count becomes 0, walk speed returns to normal, the player is returned to spawn, banked Cash stays exactly the same, and an immediate second touch does not re-trigger the penalty during the debounce window.

**Acceptance Scenarios**:

1. **Given** the arena initializes, **When** the hazards are inspected, **Then** exactly four symmetric glowing red Neon laser beams exist inside the 50-stud arena on the four arena sides — North sweeping `X` at `Z = -32`, South sweeping `X` at `Z = 32`, East sweeping `Z` at `X = 32`, and West sweeping `Z` at `X = -32` (all at `Y = 3`, endpoints within ±32) — keeping `SafeRadius = 18` clear and inside the ±50 walls, placed outside the spawn and DepositZone safe radii, assigned to the `Obstacles` collision group, and repeated initialization does not duplicate them.
2. **Given** the lasers are active, **When** a player watches them over several seconds, **Then** each beam sweeps smoothly back and forth in a continuous telegraphed loop without teleporting or jittering.
3. **Given** a player carrying cores touches an active laser beam, **When** the hit registers, **Then** their `BagCount` resets to 0, their carried cores are lost, their walk speed is restored to their normal speed, and they are returned to spawn.
4. **Given** a player has banked Cash, **When** a laser resets their carried cores, **Then** `leaderstats.Cash` is completely unchanged.
5. **Given** a player was just hit by a laser, **When** they remain in contact or touch another beam during the short hit debounce window, **Then** no additional penalty is applied until the debounce expires.
6. **Given** a player carrying no cores touches a laser, **When** the hit registers, **Then** they still receive the return-to-spawn effect with the same debounce, while Cash and bag count stay at their existing values (0 cores).

---

### User Story 5 - Minimal Live HUD (Priority: P5)

During gameplay after leaving the menu, a small, sleek dark-glass HUD sits unobtrusively on screen showing `CASH: $X` and `BAG: X/Y`. It updates live whenever Cash changes, cores are collected or dropped, or the bag upgrade changes the maximum capacity. While the main menu is open, the HUD stays hidden so the opening screen remains clean, and it persists across respawns.

**Why this priority**: Players need immediate feedback on their banked Cash and bag weight as they make risk decisions. A compact cyber-styled HUD keeps that information readable without cluttering the refreshed arena.

**Independent Test**: Join, observe that the HUD is hidden while the menu is open, enter the heist, then collect cores, deposit them, buy a bag upgrade, and get hit by a laser; confirm the HUD appears with `CASH: $X` and `BAG: X/Y`, every change is reflected immediately, and it survives respawns.

**Acceptance Scenarios**:

1. **Given** the main menu is open, **When** the player views the screen, **Then** the gameplay HUD is hidden.
2. **Given** the player enters the heist, **When** the menu closes, **Then** the compact dark-glass HUD matching the menu's cyber style appears unobtrusively below Roblox's top-left CoreGui icons (`Position = UDim2.new(0, 16, 0, 72)`, `IgnoreGuiInset = false`) and both `CASH: $X` and `BAG: X/Y` labels are visible, unobstructed, and updated immediately.
3. **Given** the HUD is visible after `ENTER HEIST`, **When** the player collects a core, deposits, is hit by a laser, or buys a bag upgrade, **Then** both the Cash and Bag labels update live to match `leaderstats.Cash`, `BagCount`, and the player's current maximum bag size (`leaderstats.MaxBagSize`, falling back to `GameConfig.Core.Carry.MaxBagSize` when absent).
4. **Given** the player respawns, **When** their character reloads, **Then** the HUD remains available with both labels visible, correct values, and no duplicate instances.
5. **Given** the player's leaderstats or `MaxBagSize` have not appeared yet, **When** the HUD initializes, **Then** it shows a safe default (`CASH: $0` and `BAG: 0/<GameConfig.Core.Carry.MaxBagSize>`) and begins reflecting real values as soon as they exist, including when `leaderstats.MaxBagSize` arrives late.

---

### User Story 6 - Refined Opening Menu & Loading Sequence (Priority: P6)

When a player joins, the showcase camera sits higher looking down at the heart of the arena — the green deposit pad, glowing cores, and slate floor — instead of staring into a flat corner wall. The dark-glass menu panel has a fixed balanced height, and while loading runs it shows only the title, tagline, live status text, and loading bar. When loading hits 100% (`VAULT UNLOCKED`), the loading bar smoothly fades and collapses while the bold `ENTER HEIST` button appears in the same space, with bold white text and a subtle dark outline over its cyan-to-blue gradient. Once ready, sleek dark pill buttons for Shop, Codes, and Settings fade in, and a subtle dark translucent top bar and vignette frame the panel. Roblox's chat interface is hidden while the menu is open and restored cleanly when the player enters the heist.

**Why this priority**: The opening menu is the first impression. A focused loading sequence, balanced layout, and clean framing make the upgrade feel polished and highlight the new arena center, without changing the existing loading timing or handoff behavior.

**Independent Test**: Join with a fresh client, watch the menu from start to handoff, and confirm the camera frames the arena center, the panel never changes height, only the four loading elements appear during loading, the loading bar fades/collapses as `ENTER HEIST` fades in at `VAULT UNLOCKED`, the button and pill styling match the description, the secondary buttons appear only when ready, a dark translucent top bar/vignette sits behind the panel, chat is hidden until `ENTER HEIST` restores it, and the existing camera/movement/fade handoff still works.

**Acceptance Scenarios**:

1. **Given** the menu opens, **When** the showcase camera is active, **Then** it is framed higher looking down at the arena center (DepositZone, cores, and slate floor) and avoids pointing at the corner/flat magenta walls, while keeping the gentle sway.
2. **Given** the menu is visible, **When** loading begins, **Then** only the title, tagline, status text, and loading bar are visible; Shop, Codes, and Settings are hidden or dimmed until loading completes.
3. **Given** loading is in progress, **When** the panel is observed, **Then** its height stays fixed and balanced (no jump or resize when the loading bar fades out or `ENTER HEIST` appears), with comfortable padding around its contents.
4. **Given** loading reaches 100% and status shows `VAULT UNLOCKED`, **When** the transition plays, **Then** the loading bar smoothly fades out/collapses and the bold `ENTER HEIST` button fades in, in place, with white text, a subtle dark text outline, and the cyan-to-blue gradient.
5. **Given** loading has completed, **When** the secondary buttons appear, **Then** Shop, Codes, and Settings render as sleek dark rounded pill buttons with subtle cyan/slate outlines, dark translucent fills, and evenly spaced horizontal layout.
6. **Given** the menu is open, **When** the player looks around the overlay, **Then** a sleek dark translucent top bar/vignette frames the panel without obscuring the arena showcase.
7. **Given** the menu is open, **When** the player looks for Roblox chat, **Then** CoreGui chat is hidden; **When** the player clicks `ENTER HEIST` or the menu closes/destroys, **Then** chat is restored cleanly.
8. **Given** the existing menu behavior, **When** the player joins, waits for loading, clicks `ENTER HEIST`, and later respawns, **Then** the loading gate, movement lock, single-transition guard, fade-out, `ResetOnSpawn = false`, and camera handoff behave exactly as before, and control passes to the normal speed rules (base plus upgrades minus carry weight).
9. **Given** the menu showcase camera is active, **When** the player clicks `ENTER HEIST` or the menu closes/cleans up/destroys, **Then** any menu camera override loop/tween is stopped immediately, `camera.CameraType` is restored to `Enum.CameraType.Custom`, and `camera.CameraSubject` is set to the player's `Humanoid` (or safely attached via `player.CharacterAdded` if the character is not ready yet).

---

### Edge Cases

- **Repeated initialization**: Re-running arena bounds, walls, trim, lighting, upgrade pads, or laser setup must reuse existing objects without duplicates, errors, or resetting gameplay state.
- **Corner seams and trim overlap**: Trim strips must be offset far enough from wall faces that they never flicker, including from extreme camera angles or while moving.
- **Wall/barrier preservation**: The four invisible 16×4 fail-safe barriers and the existing collision group behavior must remain intact after the wall restyle and resizing.
- **Carry penalty at limits**: With more cores or lower upgraded speed, effective speed never falls below 9; an empty bag restores exactly the normal speed (base plus upgrades).
- **Upgrade purchase races**: Rapid or simultaneous prompt triggers, low Cash, max level, or a player leaving mid-purchase must not double-charge, produce negative Cash, or corrupt upgrade state.
- **Bag upgrade and existing carry state**: Buying a larger bag while carrying cores increases capacity without changing current carried count, and deposits still bank everything correctly.
- **Laser hit during other states**: Laser hits on an empty bag, immediately after respawn, after a previous laser hit (debounce), or while the character is being moved must not double-punish, touch banked Cash, or throw errors.
- **Laser placement safety**: Beams must stay clear of the spawn area and DepositZone safe radii so players are not penalized while banking or spawning.
- **HUD before leaderstats, missing MaxBagSize, or during menu**: The HUD must not error when values are missing, must fall back to `GameConfig.Core.Carry.MaxBagSize` for `BAG: X/Y` when `leaderstats.MaxBagSize` is absent, must keep both `CASH: $X` and `BAG: X/Y` visible and live after `ENTER HEIST`, must stay hidden while the menu is open, and must not duplicate across respawns.
- **Menu camera and window sizes**: The camera framing must hold on different screen sizes, and the fixed-height panel must not clip its contents or buttons at supported window sizes.
- **Secondary button spam**: Repeated Shop/Codes/Settings presses must keep the existing non-blocking "Coming Soon" behavior without stacking or breaking the loading transition.
- **CoreGui chat restore**: Chat must be restored whenever the menu closes normally, is cleaned up on player leave, or the menu script is destroyed — even if the player never clicked `ENTER HEIST`.
- **Low-end hardware**: All new visuals, moving lasers, and HUD updates must stay lightweight with no heavy per-frame work so the experience remains smooth on the Intel UHD 620 / 8 GB RAM target.
- **Encoding and API validity**: All new and modified `.luau` files must be valid `--!strict` scripts, use only valid Roblox API properties, and be UTF-8 without BOM.
- **Server wiring constraint**: Server modules must be required via `script:WaitForChild(...)` in `init.server.luau` (never `script.Parent`), and `default.project.json` must stay unchanged.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The four solid perimeter walls MUST be sized so north/south and east/west walls meet cleanly at the corners with zero overlapping coplanar faces; east/west walls MUST be shortened by the north/south wall thickness.
- **FR-002**: The four solid perimeter walls MUST use dark cyber `SmoothPlastic` color RGB(28, 34, 52), remain 16 studs tall with inner faces at ±50 studs, stay in the `Walls` collision group, and remain collidable.
- **FR-003**: Thin Neon trim strips 0.6 studs tall MUST be added to the walls: cyan for north/south and magenta for east/west, slightly offset from wall faces so they never z-fight, created idempotently.
- **FR-004**: The baseplate MUST use SmoothPlastic at RGB(68, 82, 112) with reflectance 0.08, and the spawn surface styling MUST remain consistent with the arena.
- **FR-005**: Lighting MUST keep clock time at 18.7 with brightness 2.8, ambient RGB(95, 110, 145), and outdoor ambient RGB(80, 95, 130).
- **FR-006**: Bloom MUST use intensity 0.2, size 12, and threshold 2.0 to remove glare/blur while preserving neon vibrancy.
- **FR-007**: The four invisible fail-safe barriers MUST remain 16 studs tall, 4 studs thick, anchored, non-query, non-touch, shadowless, in the `Walls` collision group, and collidable.
- **FR-008**: Player movement MUST apply a progressive carry weight penalty of 1.0 stud/sec per carried core based on `BagCount`, using base walk speed 16 plus any speed upgrade bonus, with an effective minimum speed of 9.
- **FR-009**: Walk speed MUST be recalculated automatically whenever bag count, bag capacity, speed upgrade, deposit, or respawn changes, restoring normal speed when the bag is empty.
- **FR-010**: Depositing at the DepositZone MUST continue to bank all carried cores into `leaderstats.Cash` using preserved rewards (10 / 35 / 100), reset `BagCount` to 0, and restore normal walk speed.
- **FR-011**: Two glowing neon upgrade pads MUST be auto-created near `Workspace.DepositZone` with debounced ProximityPrompt interaction: a bag upgrade pad (initial cost 100, capacity 5 → 8 → 12) and a speed upgrade pad (initial cost 75, +4 studs/sec per level, base speed capped at 32).
- **FR-012**: Upgrade costs MUST scale per level, purchases MUST reject insufficient Cash or max-level triggers without deducting Cash, and successful purchases MUST deduct Cash exactly once and apply immediately.
- **FR-013**: Each upgrade pad MUST show a clear overhead BillboardGui label with the upgrade name, current level, and next cost (or maxed state), updating on every purchase.
- **FR-014**: Player bag capacity MUST default to 5 and MUST respect each player's bag upgrade level consistently in carry validation, deposits, and HUD display.
- **FR-015**: Four symmetric glowing red Neon laser beams MUST be auto-created inside the 50-stud arena on the four arena sides — North sweeping `X` at `Z = -32`, South sweeping `X` at `Z = 32`, East sweeping `Z` at `X = 32`, and West sweeping `Z` at `X = -32` (all at `Y = 3`, endpoints within ±32) — keeping `SafeRadius = 18` clear and inside the ±50 walls, outside the spawn and DepositZone safe radii, assigned to the `Obstacles` collision group, and created idempotently.
- **FR-016**: Lasers MUST sweep smoothly back and forth in a continuous, readable loop.
- **FR-017**: Touching an active laser MUST reset the player's unbanked carried cores (`BagCount = 0`), restore normal walk speed, return the player to spawn, keep banked Cash completely unchanged, and enforce a short hit debounce per player.
- **FR-018**: A compact dark-glass HUD matching the menu's cyber style MUST display both `CASH: $X` and `BAG: X/Y` visibly, updating live after `ENTER HEIST` from `leaderstats.Cash`, `BagCount`, and the player's maximum bag size (`leaderstats.MaxBagSize`, falling back to `GameConfig.Core.Carry.MaxBagSize` when missing).
- **FR-019**: The HUD MUST be hidden while the main menu is open, appear unobtrusively during gameplay below Roblox's top-left CoreGui icons (`Position = UDim2.new(0, 16, 0, 72)`, `IgnoreGuiInset = false`) so `CASH: $X` and `BAG: X/Y` are never obstructed, use `ResetOnSpawn = false`, and not duplicate across respawns.
- **FR-020**: The `Scriptable` menu camera MUST be framed higher and look down at the arena center (DepositZone, glowing cores, slate floor) rather than into a corner or flat magenta wall, keeping the existing sway.
- **FR-021**: The menu panel MUST have a fixed, balanced height with comfortable padding so it never jumps or resizes when loading finishes and `ENTER HEIST` appears.
- **FR-022**: During loading, ONLY the title, tagline, status text, and loading bar MUST be visible; Shop, Codes, and Settings MUST remain hidden or dimmed until loading completes.
- **FR-023**: When loading reaches 100% (`VAULT UNLOCKED`), the loading bar MUST smoothly fade out/collapse and the `ENTER HEIST` button MUST fade in in its place.
- **FR-024**: The `ENTER HEIST` button MUST show bold white text with a subtle dark text outline over its cyan-to-blue gradient, retaining its glow, hover feedback, and pulse.
- **FR-025**: Shop, Codes, and Settings MUST be sleek dark rounded pill buttons with `UICorner`, subtle cyan/slate `UIStroke`, dark translucent fill, even horizontal spacing via `UIListLayout`, and preserve non-blocking "Coming Soon" feedback.
- **FR-026**: A sleek dark translucent top bar/backdrop vignette MUST sit behind the menu panel without obscuring the arena showcase.
- **FR-027**: Roblox CoreGui Chat MUST be hidden while the menu is open and restored cleanly when `ENTER HEIST` is clicked or the menu cleans up/destroys.
- **FR-028**: Existing menu behavior MUST be preserved: `ResetOnSpawn = false`, loading gate before `ENTER HEIST`, single-transition guard, movement lock, fade-out, camera handoff, respawn persistence, and idempotent cleanup; after handoff, control passes to the normal speed rules. On `ENTER HEIST` and on close/cleanup, any menu camera override loop/tween MUST be stopped immediately and the default third-person follow camera MUST be restored (`CameraType = Enum.CameraType.Custom`, `CameraSubject = player's Humanoid`, handling `player.Character` or `player.CharacterAdded` safely).
- **FR-029**: Existing economy rewards (10 / 35 / 100), 50-stud spawn radius, base bag capacity of 5, collision groups (`Characters`, `Walls`, `Obstacles`), the four invisible 16×4 barriers, and `default.project.json` MUST be preserved unchanged.
- **FR-030**: Server modules MUST be wired in `init.server.luau` using `require(script:WaitForChild(...))` and never `script.Parent`.
- **FR-031**: All new and modified `.luau` files MUST be `--!strict`, use only valid Roblox API properties and events, be UTF-8 without BOM, and avoid heavy per-frame work so the low-end target (Intel UHD 620 / 8 GB RAM) stays smooth.

### Key Entities

- **Arena Perimeter Walls**: Four solid dark cyber walls enclosing the ±50-stud arena with inner faces at ±50, shortened east/west segments avoiding corner coplanar overlap, in the `Walls` group.
- **Neon Trim Strips**: Thin 0.6-stud Neon accent strips offset from wall faces (cyan north/south, magenta east/west), decorative and non-colliding.
- **Fail-Safe Barriers**: Four invisible anchored 16-stud-tall, 4-stud-thick barriers in the `Walls` group preserving containment.
- **Lighting & Atmosphere State**: Twilight lighting (18.7 / 2.8 / RGB 95,110,145 / RGB 80,95,130), bloom (0.2 / 12 / 2.0), atmosphere, and color correction tuning.
- **Slate Floor & Spawn Surface**: SmoothPlastic baseplate at RGB(68, 82, 112) with 0.08 reflectance plus styled spawn surface.
- **Carry State & Weight Penalty**: Per-player carried core count, value, effective max bag size (5/8/12), and effective walk speed = max(9, 16 + 4 × speedLevel − 1.0 × BagCount).
- **Deposit Banking**: Server-authoritative conversion of all carried cores into `leaderstats.Cash` (10/35/100 rewards) with bag reset and speed restore.
- **Upgrade Pads & Labels**: `BagUpgradePad` and `SpeedUpgradePad` near DepositZone with debounced ProximityPrompt and overhead BillboardGui showing name, level, and next cost.
- **Player Upgrade State**: Per-player bag upgrade level (max 2) and speed upgrade level (max 4, base cap 32) with scaled costs (bag from 100, speed from 75).
- **Security Lasers**: Four symmetric red Neon beams on the four arena sides (North `X` sweep at `Z = -32`, South `X` sweep at `Z = 32`, East `Z` sweep at `X = 32`, West `Z` sweep at `X = -32`, `Y = 3`, endpoints within ±32), sweeping smoothly inside the arena while keeping `SafeRadius = 18` clear and inside the ±50 walls, in the `Obstacles` group, with per-player hit debounce.
- **Laser Hit Penalty**: Reset unbanked cores to 0, restore normal speed, return player to spawn, leave banked Cash untouched.
- **Live HUD**: Dark-glass overlay showing `CASH: $X` and `BAG: X/Y` positioned below Roblox's top-left CoreGui icons (`UDim2.new(0, 16, 0, 72)`, `IgnoreGuiInset = false`), hidden during the menu, persistent across respawns without duplicating.
- **Menu Showcase Camera**: Higher, downward-looking `Scriptable` framing centered on the arena's deposit pad, cores, and slate floor with existing sway; stopped on `ENTER HEIST`/close/cleanup to restore the default third-person follow camera (`CameraType = Enum.CameraType.Custom`, `CameraSubject = player's Humanoid`).
- **Menu Panel Layout**: Fixed-height padded glass panel; loading phase shows title, tagline, status text, and loading bar only; ready phase swaps loading bar for `ENTER HEIST` and reveals pill-shaped secondary buttons.
- **CoreGui Chat Visibility**: Temporarily disabled while the menu is open and restored on `ENTER HEIST`, cleanup, or destruction.

### Assumptions & Dependencies

- **Preserved values**: Economy rewards 10 / 35 / 100, 50-stud spawn radius, base max bag 5, collision groups `Characters` / `Walls` / `Obstacles`, and the four invisible 16×4 barriers are fixed constraints.
- **Wall & barrier geometry**: Existing wall height (16 studs), thickness (2 studs), barrier geometry (16×4 at Y = 8), and inner-face extent (±50 studs) stay as configured; only wall material/color and east/west length change to remove corner overlap.
- **Trim strip placement**: Exact thickness and offset distance of the 0.6-stud Neon trim strips are polish decisions deferred to planning, provided they are offset enough to eliminate z-fighting and stay decorative.
- **Upgrade cost scaling**: Only initial costs are specified (bag 100, speed 75); both costs increase per level using a simple, clearly displayed scaling rule chosen in planning.
- **Upgrade limits**: Bag capacity levels are 5 → 8 → 12 (two upgrades); speed gains +4 per level from base 16 with base speed capped at 32 (four upgrades).
- **Upgrade persistence**: Upgrades, Cash, and bag state are session-scoped per player; no cross-session persistence is added by this feature.
- **Speed stacking**: Speed upgrades raise the player's base speed; the carry penalty always subtracts from it afterward, with the final speed never below 9. After menu handoff, laser hits, deposits, and respawns, the server's speed rules become authoritative.
- **DepositZone changes allowed**: `DepositZone.luau` may be updated to support per-player max bag size, speed recalculation, and banked-core resets, while preserving its banking semantics and rewards.
- **CoreSpawner behavior**: Core spawning, rewards, prompt behavior, and 10-core concurrent limit remain unchanged.
- **Laser safety radius**: Spawn and DepositZone safe radii for laser placement are chosen in planning (roughly the 8-stud deposit pad footprint and spawn area plus a margin) so hazards never overlap safe banking/spawning spots.
- **Laser hit debounce**: A short cooldown (on the order of 1–2 seconds) is assumed to prevent repeated penalties from lingering contact or overlapping beams.
- **HUD default values**: Before leaderstats exist, the HUD displays safe defaults (`CASH: $0`, `BAG: 0/5`) and switches to live values once available.
- **Menu timing**: Existing loading duration (1.75s), fade-out (0.35s), and status message cadence remain within their approved windows; only layout, styling, and reveal choreography change.
- **CoreGui**: Hiding applies only to Roblox's built-in chat while the menu is open; all other CoreGui elements remain untouched and chat is restored on menu close/cleanup.
- **Low-end performance**: Visual, laser, and HUD additions should remain lightweight (few instances, tween or efficient update patterns, no heavy per-frame loops) for Intel UHD 620 / 8 GB RAM.
- **Out of scope**: Persistent saves/DataStores, new shop/codes/settings screens, new core rarities or reward changes, audio, arena size changes, and modifications to `default.project.json`.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In 100% of camera sweeps around all four corners and seams, zero wall flicker or z-fighting is visible, walls match the dark cyber SmoothPlastic RGB(28, 34, 52) with cyan/magenta Neon 0.6-stud trim, and 0 escape attempts succeed across sprint, jump, and corner tests.
- **SC-002**: In 100% of launches, the scene matches the specified lighting, floor, and bloom values with visibly reduced glare, and the arena stays smooth on the stated low-end target with no heavy per-frame loops.
- **SC-003**: In 100% of carry tests, effective walk speed equals `max(9, 16 + 4 × speedLevel − 1.0 × BagCount)` after every pickup, deposit, upgrade, laser hit, and respawn.
- **SC-004**: In 100% of deposit tests, every carried core is banked into Cash at 10 / 35 / 100 rewards, `BagCount` resets to 0, and normal speed is restored with 0 double-payment incidents.
- **SC-005**: In 100% of upgrade pad tests, purchases are charged exactly once with scaled costs, bag capacity progresses 5 → 8 → 12, speed base progresses +4 per level up to 32, labels stay accurate, and insufficient Cash or maxed triggers never deduct Cash or change state.
- **SC-006**: In 100% of laser tests, exactly 4 symmetric beams sweep smoothly on the four arena sides (North `X` sweep at `Z = -32`, South `X` sweep at `Z = 32`, East `Z` sweep at `X = 32`, West `Z` sweep at `X = -32`, `Y = 3`, endpoints within ±32) keeping `SafeRadius = 18` clear and inside the ±50 walls outside spawn/deposit safe radii; hits clear unbanked cores, restore normal speed, return the player to spawn, leave banked Cash unchanged (0 loss), and respect the hit debounce.
- **SC-007**: In 100% of gameplay sessions, the HUD is hidden during the menu and after `ENTER HEIST` displays both `CASH: $X` and `BAG: X/Y` visibly below Roblox's top-left CoreGui icons (`UDim2.new(0, 16, 0, 72)`, `IgnoreGuiInset = false`) with live values matching player state within one update cycle (falling back to `GameConfig.Core.Carry.MaxBagSize` when `leaderstats.MaxBagSize` is absent), survives respawns without duplication, and uses defaults safely before leaderstats exist.
- **SC-008**: In 100% of menu sessions, the camera frames the arena center, the panel height stays constant, the loading phase shows only the four loading elements, `VAULT UNLOCKED` transitions smoothly from loading bar to `ENTER HEIST`, secondary pill buttons appear evenly spaced, the top bar/vignette renders behind the panel, CoreGui chat is hidden and always restored on close/cleanup, and clicking `ENTER HEIST`/closing restores the default follow camera (`CameraType.Custom` with `CameraSubject` = player's `Humanoid`).
- **SC-009**: 0 regressions occur in economy rewards (10 / 35 / 100), 50-stud spawn radius, base bag capacity 5, collision groups, the four invisible 16×4 barriers, loading timing, camera/movement handoff (menu camera override stopped immediately and `Custom` camera with player `Humanoid` subject restored), single-transition guard, fade-out, or respawn behavior; `default.project.json` is unchanged.
- **SC-010**: 100% of new and modified `.luau` files are `--!strict`, valid UTF-8 without BOM, use only valid Roblox API properties, and server wiring uses `require(script:WaitForChild(...))` in `init.server.luau` with zero `script.Parent` references.
