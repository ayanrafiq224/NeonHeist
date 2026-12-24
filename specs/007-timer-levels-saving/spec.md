# Feature Specification: Phase 007 — Final Release (Timer, Levels, Saving, Mobile, Retention & Monetization)

**Feature Branch**: `007-timer-levels-saving`  
**Created**: 2026-12-23  
**Status**: Draft  
**Input**: User description: "Add Phase 007 (Final Release) to NeonHeist: 1. Mobile Performance & Lag Fix: Reduce unnecessary per-frame operations, optimize laser/core updates, disable heavy shadows/particles on low-end/mobile clients, and clean up connections/instances to avoid memory leaks. 2. Mobile On-Screen Controls: Provide responsive, thumb-friendly mobile UI buttons (Forward/Back/Left/Right movement or D-pad, Jump, and a dedicated Collect/Interact Core button) visible only on touch devices (`UserInputService.TouchEnabled`) so mobile players never struggle with controls. 3. DataStore Player Saving: Persist Cash, BagLevel, SpeedLevel, UnlockedLevel, BestRoundCash, and WinStreak using DataStoreService with pcall retries, PlayerRemoving save, BindToClose save, and safe defaults for new players (plus graceful Studio fallback if API Services are disabled). 4. 60-Second Heist Shift Timer & Laser Surge: Add a top-center round timer (01:00 to 00:00). In the last 15 seconds trigger "Laser Surge" (faster lasers + subtle warning glow). At 00:00, safely cash out deposited cores, apply 50% penalty or loss to undeposited bag cores, show a 3-second summary card (Cash Earned, Cores Deposited, Level Progress, Best Score), and auto-reset the round. 5. Stage/Level Progression (Levels 1–4 in GameConfig.luau): Reuse the same compact arena with progressive scaling (Level 1: 2 slow lasers, $0 unlock, 60s; Level 2: 4 normal lasers, $250 target, 60s; Level 3: 4 fast lasers, $1000 target, 55s; Level 4: 4 fast reversing lasers, $3000 target, 50s). Clearing the deposit target unlocks the next level. 6. Replayability & Retention Strategy: Add a Risk-Reward Streak Bonus (consecutive clean deposits without laser hits increase multiplier), Personal Best tracking per level, Daily/Session Milestones (e.g., Deposit 5/15/30 cores for bonus cash), and instant zero-loading round restarts to encourage "one more run" gameplay. Include a HUD audio mute toggle. 7. Real Robux Monetization (`MarketplaceService` module, server-authoritative): Keep the game free-to-play with fixed-value, transparent optional purchases only (no random loot boxes). Configure placeholder IDs in GameConfig.luau for: Gamepasses (permanent): `2x Cash Pass` and `Extra Bag (+3 Slots)`; Developer Products (repeatable): `+15s Extra Time` (offered during final 10s), `Instant Cash Pack`, and `Server Epic Core Rain` (30s high-value core spawn for everyone in the server). Include proper `ProcessReceipt` handling and graceful no-op fallback if IDs are 0 in Studio."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Timed Heist Shifts, Laser Surge & End-of-Shift Settlement (Priority: P1)

A player enters a heist shift and sees a top-center timer counting down from the level's shift length (for example `01:00` to `00:00`). In the final 15 seconds, the HUD announces **Laser Surge**: the arena lasers speed up and adopt a subtle warning glow without obscuring gameplay. When the timer reaches `00:00`, already-deposited Cash stays safe, cores still in the player's bag are liquidated at a 50% penalty (half of their normal value is kept and half is forfeited), a 3-second summary card appears showing Cash Earned, Cores Deposited, Level Progress, and Best Score, and the next shift begins automatically without a loading screen.

**Why this priority**: The timed shift, settlement, and summary define the complete core loop of the final game. Without a clear start, climax, payoff, and immediate restart, progression, retention, and monetization have nothing to attach to.

**Independent Test**: Enter a shift, watch the timer count down, verify the surge starts at 15 seconds remaining, carry cores into the 15-second window and also deposit some earlier, let the timer hit zero, and verify settlement, summary fields, 3-second display, and automatic reset. No menu reload or teleport loading occurs.

**Acceptance Scenarios**:

1. **Given** a player starts a shift on a level with a 60-second duration, **When** the shift begins, **Then** a top-center timer displays `01:00` and counts down each second to `00:00`.
2. **Given** a shift has more than 15 seconds remaining, **When** the player observes the lasers, **Then** lasers run at the level's normal speed and no Laser Surge warning is displayed.
3. **Given** the shift timer reaches 15 seconds remaining, **When** the final phase begins, **Then** all active lasers speed up (by default 1.5× their level speed), a subtle red/warning glow and "LASER SURGE" indicator appear, and gameplay remains readable.
4. **Given** the timer reaches `00:00` with cash already deposited and cores still in the bag, **When** the shift ends, **Then** deposited Cash is untouched, carried cores are settled at 50% of their normal cash value (the other 50% is forfeited), and no new laser hits can occur during settlement.
5. **Given** settlement completes, **When** the summary card appears, **Then** it shows Cash Earned, Cores Deposited, Level Progress, and Best Score for that shift, remains visible for 3 seconds, and then disappears.
6. **Given** the summary card finishes its 3-second display, **When** the next shift starts automatically, **Then** the timer resets to the active level's full duration, per-shift stats reset, the player is returned to the spawn area, and no loading screen or teleport occurs.
7. **Given** the player earns 15 extra seconds from the optional `+15s Extra Time` purchase during the final 10 seconds, **When** the time is added, **Then** the timer immediately increases by 15 seconds; Laser Surge is active whenever remaining time is 15 seconds or less and returns to normal when the timer rises above 15 seconds.

---

### User Story 2 - Four-Stage Level Progression (Priority: P2)

Players progress through four levels on the same compact arena, each scaling difficulty and rewards rather than requiring new maps or loading screens. Clearing a level's deposit target during a shift unlocks the next level immediately. Unlocked levels and best results persist, and players can choose any unlocked level for the next shift.

**Why this priority**: Level progression gives the core loop structure and a reason to keep replaying. The arena is reused, so the levels are defined by laser behavior, shift duration, and deposit targets rather than new content.

**Independent Test**: Start on Level 1, confirm 2 slow lasers and a 60-second shift; meet each level's deposit target in turn and verify the next level unlocks; verify laser count/speed, shift duration, and targets for Levels 1–4; verify a locked level cannot be selected; verify unlocked levels survive rejoin.

**Acceptance Scenarios**:

1. **Given** a new player starts the game, **When** they view available levels, **Then** Level 1 is unlocked for free, Levels 2–4 are locked, and Level 1 runs for 60 seconds with 2 slow lasers and a $0 target.
2. **Given** the player plays Level 1 and completes a shift, **When** the shift settles (Level 1 target $0 is met), **Then** Level 2 unlocks and the player can select it from the next shift onward.
3. **Given** Level 2 is unlocked, **When** the player plays Level 2, **Then** the arena has 4 normal-speed lasers, a 60-second shift, and a $250 in-shift deposit target that unlocks Level 3 when reached.
4. **Given** Level 3 is unlocked, **When** the player plays Level 3, **Then** the arena has 4 fast lasers, a 55-second shift, and a $1000 in-shift deposit target that unlocks Level 4 when reached.
5. **Given** Level 4 is unlocked, **When** the player plays Level 4, **Then** the arena has 4 fast reversing lasers, a 50-second shift, and a $3000 in-shift deposit target that marks Level 4 mastery; all levels remain replayable.
6. **Given** the player reaches a level's deposit target mid-shift, **When** the target is reached, **Then** the next level unlocks immediately, the HUD shows the level cleared state, the current shift continues, and the next auto-reset advances to the newly unlocked level unless the player selects another unlocked level.
7. **Given** a level is locked, **When** the player tries to start it, **Then** the game prevents selection, explains the unlock requirement, and keeps the current unlocked level active.
8. **Given** the player has unlocked Levels 1–3, **When** they rejoin later, **Then** Levels 1–3 remain unlocked and the game resumes on the highest unlocked level by default.

---

### User Story 3 - Persistent Player Progress (Priority: P3)

A returning player finds their Cash, bag upgrade level, speed upgrade level, unlocked level, per-level best round cash, and clean streak restored exactly as they left them. New players begin with safe defaults. Saving happens when a player leaves and when the server shuts down, retries transient failures, and degrades gracefully in Studio when persistence services are unavailable.

**Why this priority**: Progression, personal bests, upgrades, and purchases are meaningless if lost between sessions. Reliable persistence is also a prerequisite for safe monetization.

**Independent Test**: Modify every persisted value, leave the game, rejoin, and confirm each value matches. Re-run in an environment where persistence is unavailable and confirm the game remains playable using session-only values with no errors. Simulate a failed save and verify retries.

**Acceptance Scenarios**:

1. **Given** a brand-new player joins with no saved record, **When** their profile loads, **Then** they receive safe defaults: Cash 0, BagLevel 0, SpeedLevel 0, UnlockedLevel 1, BestRoundCash 0 for each level, and WinStreak 0.
2. **Given** a player earns Cash, buys bag and speed upgrades, unlocks a level, sets a best round cash, and builds a streak, **When** they leave the game, **Then** all six values are saved and restored on rejoin.
3. **Given** a save attempt encounters a transient failure, **When** the system saves, **Then** it retries a bounded number of times with backoff and reports the failure without corrupting the player's in-memory progress.
4. **Given** the server is shutting down while players are present, **When** shutdown begins, **Then** every online player's current data is saved before the server closes.
5. **Given** saved data is missing fields, has wrong types, or is older/invalid, **When** it is loaded, **Then** each invalid field safely falls back to its default without discarding valid fields or crashing.
6. **Given** the game runs in Studio or an environment where persistence services are disabled, **When** a player joins, leaves, or the server stops, **Then** the game uses an in-memory session profile and no save/load errors block gameplay.
7. **Given** a player is mid-shift when they leave, **When** they leave, **Then** the latest earned values are included in the save attempt.

---

### User Story 4 - Replayability & Retention: Streak Bonus, Personal Bests, Milestones, Mute & Instant Restarts (Priority: P4)

Players are rewarded for taking risks cleanly and for coming back for "one more run." Consecutive clean deposits increase a payout multiplier; taking a laser hit resets it. Each level tracks a personal best round cash. Session/daily milestones award bonus Cash at 5, 15, and 30 deposited cores. The summary flows straight into the next shift with zero loading. A HUD speaker button toggles all game audio on or off.

**Why this priority**: These systems turn a functional timed loop into a replayable experience and support retention without adding new maps.

**Independent Test**: Make consecutive clean deposits and confirm the multiplier increases and pays more; get hit by a laser and confirm it resets; set and beat a personal best per level; deposit 5, 15, and 30 cores and confirm each milestone bonus pays once; toggle mute and verify audio stops/resumes; confirm shifts restart immediately after the summary.

**Acceptance Scenarios**:

1. **Given** a player has no active streak, **When** they make a clean deposit of one or more cores without having been hit by a laser since their previous deposit, **Then** their clean streak increments and the deposit payout includes the streak multiplier.
2. **Given** the streak bonus is active, **When** the player makes another clean deposit, **Then** the multiplier increases by +0.25× per consecutive clean deposit, capped at 2.0× (1.25×, 1.5×, 1.75×, 2.0×), and the HUD shows the current multiplier/streak.
3. **Given** the player has any streak, **When** a laser hits them, **Then** the streak resets to 0 and the multiplier returns to 1.0× immediately.
4. **Given** a player completes a shift, **When** the shift's cash earned exceeds that level's stored BestRoundCash, **Then** the personal best for that level updates, is shown on the summary, and is saved on leave/shutdown.
5. **Given** a player deposits their 5th, 15th, or 30th core in the active milestone cycle, **When** each threshold is crossed, **Then** a one-time bonus Cash award is granted (defaults: $100 / $400 / $1000), a milestone notification appears, and the same threshold does not pay again in that cycle.
6. **Given** a new session starts or the daily UTC reset passes, **When** milestones are checked, **Then** milestone progress for the new cycle starts at 0 and thresholds can be earned again.
7. **Given** the summary card is counting down, **When** 3 seconds elapse, **Then** the next shift begins immediately with no loading screen, and the player can start playing without extra confirmation.
8. **Given** the HUD is visible, **When** the player presses the audio mute toggle, **Then** all game-managed audio (music and sound effects) mutes immediately, the button visually reflects muted state, pressing again restores audio, and the choice holds for the session and does not affect other players.
9. **Given** the streak and milestones are active during a shift, **When** the shift ends, **Then** milestone bonuses already earned stay in Cash, and the summary reflects the shift's total Cash Earned.

---

### User Story 5 - Transparent, Server-Authoritative Robux Monetization (Priority: P5)

NeonHeist remains free-to-play. Players can optionally buy fixed-value, clearly described items with Robux: two permanent gamepasses (`2x Cash Pass` and `Extra Bag (+3 Slots)`) and three repeatable developer products (`+15s Extra Time`, offered during the final 10 seconds; `Instant Cash Pack`; and `Server Epic Core Rain`, a 30-second high-value core event for everyone in the server). Every purchase is verified and granted by the server, receipts are processed exactly once, and purchases are unavailable/no-op when placeholder product IDs are 0.

**Why this priority**: Monetization sustains the game, and it must be safe, transparent, exploiter-resistant, and non-disruptive to free players before release.

**Independent Test**: With configured test IDs, purchase each pass and product and verify correct permanent or repeatable effects, server-wide rain visibility, and receipt idempotency. With IDs set to 0 (Studio placeholder), verify purchase surfaces are disabled or hidden and no errors occur. Confirm no purchase contains randomized rewards.

**Acceptance Scenarios**:

1. **Given** the `2x Cash Pass` is owned, **When** the player earns Cash from core deposits (including streak bonuses) or milestone rewards, **Then** the granted Cash is doubled; if the pass is not owned, normal Cash is granted. The pass does not multiply the fixed Cash amount from the `Instant Cash Pack`.
2. **Given** the `Extra Bag (+3 Slots)` pass is owned, **When** the player's maximum bag capacity is calculated, **Then** it is 3 slots higher than the same upgrade state without the pass (base 5 → 8; with bag upgrades 8 → 11 and 12 → 15), applied consistently for collecting, HUD, and deposits.
3. **Given** a shift has 10 seconds or less remaining and the `+15s Extra Time` product is configured, **When** the player views the HUD, **Then** a clearly labeled `+15s Extra Time` offer is shown; purchasing it adds 15 seconds to the active shift and can be purchased repeatedly while the offer is available.
4. **Given** the player is offered `+15s Extra Time` outside the final 10 seconds or during the summary/menu, **When** they look for the offer or attempt the purchase, **Then** the offer is not shown and the server rejects/does not grant the time extension.
5. **Given** the player purchases the `Instant Cash Pack`, **When** the receipt is processed, **Then** the configured fixed Cash amount (default $1000) is added to their Cash immediately, unaffected by the 2x pass.
6. **Given** any player purchases `Server Epic Core Rain`, **When** the receipt is processed, **Then** all players in the server receive a visible announcement and for 30 seconds the server spawns high-value Epic cores at an increased rate; the event applies to everyone in the server, including the buyer.
7. **Given** a purchase receipt is received, **When** it is processed, **Then** the server verifies it server-side, grants the reward exactly once per purchase identifier, returns a granted result only after the grant succeeds, and returns a retryable result on transient failure so Roblox can retry; duplicate deliveries never double-grant.
8. **Given** any placeholder purchase ID is 0 or unset, **When** the player views purchase options or triggers a purchase, **Then** the purchase is hidden/disabled or safely ignored with no Robux charge, no errors, and gameplay continues normally.
9. **Given** a player owns a gamepass, **When** ownership is checked and the check fails transiently, **Then** the system fails safe (no unearned bonus), retries or rechecks, and does not crash.
10. **Given** the shop/offer surfaces, **When** any purchase is displayed, **Then** its exact fixed contents are stated in plain language, the price is shown by Roblox at purchase time, there are no random/loot-box rewards, and all five configured items are discoverable when IDs are set.

---

### User Story 6 - Mobile On-Screen Controls (Priority: P6)

Players on touch devices get responsive, thumb-friendly on-screen controls overlaid in ergonomic corners: a movement D-pad or directional buttons (forward/back/left/right), a jump button, and a dedicated Collect/Interact Core button. Controls appear only on touch devices, hide during the menu and summary card, never cover essential HUD information, and support multi-touch so players can move, jump, and collect smoothly.

**Why this priority**: Mobile players must be able to play without fighting default Roblox touch controls, and touch devices are a primary audience for the low-end performance work.

**Independent Test**: Join on a touch device, confirm controls appear and the menu/summary hide them; perform movement in all four directions, jump, and collect a nearby core using only the on-screen controls, including pressing two controls at once. Join on a non-touch device and confirm none of the mobile controls appear.

**Acceptance Scenarios**:

1. **Given** the game runs on a touch device, **When** gameplay starts after the menu closes, **Then** the on-screen movement controls, Jump button, and Collect/Interact Core button appear in thumb-friendly bottom corners.
2. **Given** the game runs on a non-touch device (keyboard/mouse or gamepad only), **When** the player joins, **Then** the mobile control overlay is never shown and normal inputs behave as before.
3. **Given** the player presses and holds forward, back, left, or right, **When** the button is pressed, **Then** the character moves in that direction relative to the camera with responsive press/release feedback and stops when released.
4. **Given** the player presses Jump, **When** the character is grounded, **Then** the character jumps using the normal jump rules and the button does not trigger movement or collection.
5. **Given** one or more collectible cores are within interaction range, **When** the player presses the dedicated Collect/Interact Core button, **Then** the nearest eligible core is collected exactly as if the player had activated its prompt, with bag-capacity limits respected; if no core is in range or the bag is full, a clear non-blocking feedback is shown and no error occurs.
6. **Given** the player uses multiple fingers simultaneously, **When** moving and jumping or moving and collecting at the same time, **Then** both inputs register without one cancelling the other.
7. **Given** the main menu or end-of-shift summary card is open, **When** the overlay is displayed, **Then** the mobile controls are hidden and do not capture touches intended for menu/summary buttons.
8. **Given** different phone aspect ratios and safe-area notches, **When** the game is played in portrait or landscape-compatible layouts, **Then** the controls remain fully visible, inside safe bounds, and do not overlap the timer, Cash/Bag HUD, or audio mute toggle.

---

### User Story 7 - Mobile Performance, Effect Scaling & Leak Cleanup (Priority: P7)

Low-end and mobile clients run smoothly by avoiding unnecessary per-frame work, keeping laser and core updates lightweight, reducing or disabling heavy shadows and non-essential particle effects on low-end/mobile devices, and cleaning up connections and instances after rounds, respawns, and player departure so repeated play does not leak memory or accumulate duplicate objects.

**Why this priority**: Performance and stability protect every feature above, especially on mobile where players spend entire sessions and where frame drops or leaks directly cause churn.

**Independent Test**: Play multiple consecutive shifts on a low-end/mobile profile while watching frame rate, object count, and connection usage; verify effects scale down on mobile/low-end, no duplicate lasers/UI accumulate, and leaving/rejoining cleans up objects and connections.

**Acceptance Scenarios**:

1. **Given** a player is on a mobile/touch or low-end device, **When** the game starts, **Then** heavy shadows and non-essential particle effects are disabled or reduced while gameplay-critical visuals (lasers, cores, deposit zone, timer, controls) remain clearly visible.
2. **Given** a higher-end desktop device, **When** the game starts, **Then** full visual quality remains available without being downgraded by the mobile/low-end profile.
3. **Given** a shift has idle or active cores and moving lasers, **When** the game runs, **Then** there is no unnecessary per-frame scanning or updating of every core/laser; visual updates remain smooth and frame time stays stable as the number of active objects changes.
4. **Given** a player completes 10 consecutive auto-reset shifts, **When** instance counts and active connections are inspected, **Then** no duplicate lasers, GUIs, timers, prompts, or lingering event connections accumulate beyond a small bounded steady state.
5. **Given** a player respawns, is hit by a laser, leaves the server, or the server shuts down, **When** cleanup runs, **Then** temporary connections, tweens, and UI objects associated with that player/round are disconnected/destroyed and no errors are raised.
6. **Given** a low-end mobile device plays Levels 3–4 with four lasers and active cores, **When** measured during steady gameplay, **Then** the experience targets at least 30 frames per second on average with no persistent frame-time spikes caused by update logic.
7. **Given** the server spawns and despawns cores over a long session, **When** old cores are removed or the shift resets, **Then** their instances and connections are released and memory usage does not grow without bound.

---

### Edge Cases

- **Timer boundaries**: Laser Surge starts exactly when remaining time becomes 15 seconds or less; at `00:00` settlement fires once even if multiple timers/events coincide; no negative timer or double settlement occurs.
- **Extra time at the buzzer**: Buying `+15s Extra Time` at 1 second remaining raises the timer to 16 seconds, exits Laser Surge if time is now above 15 seconds, and re-enters surge when it drops back to 15 seconds.
- **Shift end during laser contact/death/respawn**: Ending a shift pauses or cancels pending laser penalties, settles the bag at 50% value, and never removes already-banked Cash.
- **Summary while leaving/menu**: If a player leaves during the summary, their data still saves; summary and auto-reset do not overlap the main menu or mobile controls.
- **Zero-valued shift**: A shift with no deposits and no carried cores shows $0 Cash Earned and 0 Cores Deposited, advances Level 1's $0 clear only once, and still auto-resets normally.
- **Level target overshoot**: Deposits that exceed the remaining target count fully toward Cash; target progress is capped at 100% and unlocks the next level only once.
- **Level 4 cleared**: Completing Level 4's target keeps Level 4 replayable, records the best, and does not error or try to unlock a nonexistent Level 5.
- **Locked level selection**: Attempting to choose a locked level is rejected with a clear message and leaves the active level unchanged.
- **Saving failures and Studio**: Persistence disabled, request throttling, timeout, corrupted record, or server shutdown while saves are in flight must never crash gameplay or overwrite valid data with defaults; retries are bounded and failures are logged.
- **BindToClose timing**: Shutdown save must complete or hit a safe bound before the server closes; players already saved on leave must not be saved twice with stale data.
- **Streak edge cases**: Depositing zero cores does not increase streak or pay a multiplier; multiple clean deposits in one trip each count if valid; a laser hit with an empty bag still resets the clean streak; laser hits during settlement do not alter the settled result.
- **Milestone edge cases**: Crossing multiple thresholds in one deposit awards each crossed bonus once; duplicate milestone events or rejoining in the same cycle cannot double-pay; a daily reset crossing mid-session resets progress cleanly.
- **Personal best ties**: Equal-to-best does not lower or corrupt the record; only strictly higher Cash updates the displayed record.
- **Mute with no audio**: Toggling mute when no soundtrack or sound is playing still switches state cleanly and applies to future audio in the session.
- **Mobile multi-touch and safe areas**: Pressing multiple buttons, releasing outside a button, rotating/resizing, or using a device with a notch must not leave movement stuck or controls clipped; controls hide in menu/summary and never appear on non-touch devices.
- **Purchase timing and duplicates**: `+15s Extra Time` purchased twice quickly extends time twice only if both receipts are valid; duplicate receipts do not extend twice. Buying `Instant Cash Pack` or `Server Epic Core Rain` while another rain is active resolves predictably (rain restarts/extends from purchase) without stacking unbounded spawns. Unknown product IDs or 0 placeholder IDs never grant rewards or error.
- **Gamepass check failures**: A transient ownership-check failure grants no bonus (fail closed) and rechecks later; a player who owns the pass after a failure still gets it once the check succeeds.
- **Server Epic Core Rain with empty server/leaving buyer**: The 30-second event applies to all currently connected players, cleans up its timers/connections after 30 seconds, and a buyer leaving immediately after purchase still triggers the server event and receipt grant.
- **Low-end classification**: A device that reports touch support is treated as mobile for effect reduction; no device is stuck with heavy effects if it is low-end; visuals never become unreadable on low-end.
- **Repeated setup/rounds**: Re-running round setup, spawning/despawning cores, or resetting shifts must be idempotent and never duplicate lasers, UI, timers, prompts, or connections.
- **Encoding and API validity**: All Luau source remains `--!strict`, UTF-8 without BOM, uses valid Roblox API properties/events, and keeps `default.project.json` unchanged and existing server module wiring conventions.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001 (Timer)**: The game MUST display a top-center round timer in `MM:SS` format during active shifts, counting down from the level's configured shift duration to `00:00`.
- **FR-002 (Laser Surge)**: When remaining shift time is 15 seconds or less, the game MUST activate Laser Surge: all active lasers move 1.5× faster and a subtle warning glow plus a "LASER SURGE" indicator are shown; normal speed returns if time is extended above 15 seconds.
- **FR-003 (Shift settlement)**: At `00:00`, the game MUST settle the shift exactly once: deposited Cash remains untouched, carried bag cores are auto-liquidated at 50% of their normal cash value (50% forfeited), hazards stop affecting the player during settlement, and the bag is cleared.
- **FR-004 (Summary card)**: Settlement MUST show a 3-second summary card containing Cash Earned, Cores Deposited, Level Progress, and Best Score, then auto-start the next shift with no loading screen, resetting timer/round stats/player position and active cores.
- **FR-005 (Levels)**: Levels 1–4 MUST reuse the same arena with these configurations: Level 1 — 2 slow lasers, $0 target, 60s; Level 2 — 4 normal lasers, $250 target, 60s; Level 3 — 4 fast lasers, $1000 target, 55s; Level 4 — 4 fast reversing lasers, $3000 target, 50s. Relative laser speeds are defined as slow, normal, fast, and fast reversing, and Laser Surge applies on top of all levels.
- **FR-006 (Level unlock)**: Clearing a level's in-shift deposit target MUST unlock the next level once; Level 1 ($0) unlocks Level 2 after a completed first shift, Level 2's $250 unlocks Level 3, Level 3's $1000 unlocks Level 4, and Level 4's $3000 is the final mastery goal. Level progress toward target counts base deposit value before optional bonus multipliers.
- **FR-007 (Level selection)**: Players MUST be able to select any unlocked level for the next shift; locked levels cannot be started and show their unlock requirement. The next auto-reset advances to a newly unlocked level by default unless the player selects another unlocked level; the highest unlocked level is selected on rejoin.
- **FR-008 (Persisted fields)**: The game MUST persist `Cash`, `BagLevel`, `SpeedLevel`, `UnlockedLevel`, `BestRoundCash` (per level), and `WinStreak` across sessions.
- **FR-009 (Save reliability)**: Player data MUST be loaded on join with safe defaults for new/corrupt/missing fields, saved on player leave, saved for all online players during server shutdown, and retried with bounded backoff on transient failures; saves must be idempotent and safe against concurrent/duplicate calls.
- **FR-010 (Studio fallback)**: When persistence services/API access are unavailable, the game MUST run using an in-memory session profile with the same defaults and gameplay behavior, with no blocking errors or data-loss prompts.
- **FR-011 (Streak bonus)**: Consecutive clean deposits (deposit with at least one core and no laser hit since the previous qualifying deposit) MUST increase a payout multiplier by +0.25× per step, starting at 1.25× for the first clean deposit and capping at 2.0×; any laser hit resets the streak to 0 and multiplier to 1.0×; `WinStreak` persists the clean streak. The HUD MUST show the current streak/multiplier.
- **FR-012 (Personal best)**: Each level MUST maintain a personal best round cash value (`BestRoundCash` per level), updated only when a shift's Cash Earned is strictly higher, displayed on the summary, and persisted.
- **FR-013 (Milestones)**: The game MUST track cores deposited and award one-time bonus Cash at thresholds 5, 15, and 30 (defaults $100, $400, $1000) per milestone cycle; thresholds crossing in one deposit each pay once; progress resets at a new session and at the daily UTC reset without double-paying.
- **FR-014 (Instant restart)**: Auto-reset after the 3-second summary MUST start the next shift immediately without any loading screen, teleport, or extra confirmation, supporting rapid "one more run" play.
- **FR-015 (Audio mute)**: The HUD MUST include an accessible audio mute toggle that immediately mutes/unmutes all game-managed audio, visually reflects state, and persists for the session without affecting other players.
- **FR-016 (Mobile controls)**: Touch devices (`TouchEnabled`) MUST show responsive, thumb-friendly on-screen controls: forward/back/left/right movement (D-pad or directional buttons), Jump, and a dedicated Collect/Interact Core button. Controls MUST appear only on touch devices, support multi-touch, respect safe areas, never overlap critical HUD, and hide while the menu or summary card is open.
- **FR-017 (Collect button behavior)**: The Collect/Interact Core button MUST collect the nearest eligible core in interaction range using the same rules as normal core prompts (including bag capacity checks); if none is eligible, it provides non-blocking feedback and never errors.
- **FR-018 (Movement button behavior)**: Movement buttons MUST move the character relative to the camera while held and stop on release; Jump MUST use normal character jump rules without triggering movement/collection.
- **FR-019 (Performance)**: Gameplay MUST avoid unnecessary per-frame work; laser and core updates MUST be lightweight and event/state driven where possible so frame time remains stable as object counts change.
- **FR-020 (Low-end/mobile effects)**: Mobile/touch and low-end clients MUST disable or reduce heavy shadows and non-essential particle effects while preserving readability of gameplay-critical visuals; higher-end desktops may keep full effects.
- **FR-021 (Leak cleanup)**: The game MUST clean up connections, tweens, temporary instances, and per-round/per-player objects on respawn, laser reset, round reset, player leave, and server shutdown so repeated rounds do not accumulate duplicate objects or unbounded memory.
- **FR-022 (Monetization catalog)**: The game MUST expose fixed-value, transparent optional Robux purchases configured via placeholder IDs in the shared game configuration: gamepasses `2x Cash Pass` and `Extra Bag (+3 Slots)`; developer products `+15s Extra Time`, `Instant Cash Pack`, and `Server Epic Core Rain`. No randomized/loot-box rewards are allowed, and free players retain the full core game.
- **FR-023 (2x Cash Pass)**: Owners of `2x Cash Pass` MUST receive double Cash from core deposit payouts (including streak bonuses) and milestone rewards; `Instant Cash Pack` grants its fixed amount without multiplication.
- **FR-024 (Extra Bag Pass)**: Owners of `Extra Bag (+3 Slots)` MUST have +3 maximum bag capacity applied consistently to collecting, HUD, and deposits on top of all bag upgrade states (5→8 base, 8→11, 12→15).
- **FR-025 (+15s Extra Time)**: `+15s Extra Time` MUST be offered only during the final 10 seconds of an active shift, add 15 seconds per valid purchase, be repeatable while offered, and be rejected server-side outside that window or during summary/menu; timer and Laser Surge states update immediately.
- **FR-026 (Instant Cash Pack)**: `Instant Cash Pack` MUST add its configured fixed Cash amount (default $1000) immediately on valid receipt, independent of the 2x pass.
- **FR-027 (Server Epic Core Rain)**: `Server Epic Core Rain` MUST announce and run a 30-second server-wide event spawning high-value Epic cores at an increased rate for all players in the server, restarting/extending cleanly on repeat purchase without unbounded stacking, and cleaning up its timers/connections afterward.
- **FR-028 (Server-authoritative receipts)**: All purchases MUST be granted server-side; receipt processing MUST be idempotent per purchase identifier, grant rewards only on valid configured products, return a granted decision only after successful grant, return a retryable decision on transient failure, handle player/gamepass lookup failures safely, and clean up without errors.
- **FR-029 (Placeholder ID fallback)**: Product/gamepass IDs default to 0 placeholders in configuration; when an ID is 0 or unset, the related purchase MUST be hidden/disabled or safely ignored with no charge, no grant, and no errors in Studio or production.
- **FR-030 (Preservation)**: Existing behavior MUST be preserved where not explicitly changed: arena layout and safe zones, collision groups, economy rewards (10/35/100), 4-laser paths, upgrade pads and costs, existing menu/loading/camera handoff, HUD Cash/Bag display, and `default.project.json`.
- **FR-031 (Code standards)**: All new/modified Luau files MUST be `--!strict`, UTF-8 without BOM, use valid Roblox API properties/events, keep server modules wired via `require(script:WaitForChild(...))`, and avoid heavy per-frame work suitable for low-end/mobile targets.

### Key Entities

- **PlayerProfile**: The persisted player record containing `Cash` (current currency), `BagLevel` (bag upgrade level), `SpeedLevel` (speed upgrade level), `UnlockedLevel` (highest unlocked stage 1–4), `BestRoundCash` (best shift Cash Earned per level), and `WinStreak` (current clean deposit streak), plus safe defaults/version validation.
- **HeistShift (Round)**: One timed run on the active level with remaining time, current level, round stats (Cash Earned, Cores Deposited, base deposit progress toward target), surge/settlement/summary state, active status, and auto-reset behavior.
- **LevelDefinition**: Level 1–4 configuration containing unlock/target value, shift duration, laser count, laser speed profile (slow/normal/fast/fast reversing), and target progress requirement.
- **Core**: Collectible arena object with rarity/cash value, active/prompt state, and lifecycle (spawn, collect, carry, deposit, settle, despawn); during Core Rain, Epic cores spawn at increased rate for the server event window.
- **Deposit & Streak State**: Tracks per-shift deposited core count and value, clean streak count, streak multiplier, and milestone progress toward 5/15/30 thresholds with one-time bonus grants.
- **Timer/Surge State**: Top-center timer value, Laser Surge active flag when remaining ≤15s, warning glow state, and extension handling for +15s purchases.
- **Summary Card**: 3-second end-of-shift display containing Cash Earned, Cores Deposited, Level Progress, and Best Score, then triggering auto-reset.
- **TouchControlOverlay**: Touch-only UI containing directional movement controls, Jump, and Collect/Interact Core button with multi-touch and safe-area handling, plus visibility rules tied to menu/summary/gameplay and touch capability.
- **AudioPreference**: Session-scoped mute state controlled by the HUD audio toggle, applied to all game-managed audio.
- **MonetizationCatalog**: Configured placeholder IDs and effects for two gamepasses (`2x Cash Pass`, `Extra Bag (+3 Slots)`) and three developer products (`+15s Extra Time` offered final 10s, `Instant Cash Pack`, `Server Epic Core Rain` for 30s server-wide), plus ownership/entitlement state and receipt ledger.
- **PerformanceProfile**: Device-quality classification (mobile/touch or low-end vs. desktop) controlling shadow/particle reduction, plus cleanup tracking for connections/instances across rounds and players.

## Assumptions

- **Level target interpretation**: The dollar value listed for each level is that level's in-shift deposit target to clear it and unlock the next level; Level 1's $0 target means Level 2 unlocks after the player's first completed shift, while Level 4's $3000 target is the final mastery goal. Targets count base core deposit value before streak/gamepass/milestone bonuses.
- **Un-deposited core penalty**: The 50% penalty is implemented as auto-liquidating carried cores at 50% of normal cash value at shift end (half kept, half forfeited), rather than losing 100%, so the risk is fair and measurable. Already-deposited Cash is never reduced.
- **Streak defaults**: Streak multiplier is `min(2.0, 1.0 + 0.25 × cleanStreak)` after incrementing on a clean deposit (first clean deposit 1.25×, capped at 2.0×); laser hits reset it to 0/1.0×. `WinStreak` stores the clean streak value.
- **Laser speed profiles**: Level 2 normal matches the existing 4.5-second sweep baseline; Level 1 slow is slower (6.0s baseline); Level 3/4 fast use a shorter baseline (3.0s); Level 4 "fast reversing" starts opposing sweeps and reverses direction at endpoints with fast speed. Laser Surge multiplies sweep speed by 1.5×.
- **Milestones**: Defaults are 5 cores → $100, 15 cores → $400, 30 cores → $1000; milestone progress is per-session with a daily UTC reset cycle and bonuses are granted once per threshold per cycle.
- **Economy amounts**: Instant Cash Pack grants a fixed $1000 by default; 2x Cash Pass doubles core deposit Cash (including streak modifiers) and milestone bonuses, but not the Instant Cash Pack's fixed grant. Extra Bag adds +3 on top of base/upgraded bag sizes.
- **Laser Surge**: Active whenever remaining time ≤15s; if +15s Extra Time pushes remaining above 15s, surge temporarily deactivates until remaining drops to 15s again.
- **Core Rain behavior**: Repeat purchases restart the 30-second window from the new purchase time; active Core Rain windows are bounded and never leave orphaned timers/connections.
- **Data model**: `BestRoundCash` is stored as per-level best values (Levels 1–4), with 0 defaults; all other persisted fields are scalar defaults as stated in FR-008/FR-009. Daily milestone progress may be session-scoped and is not required to be part of the six explicitly listed persisted fields.
- **Mobile controls**: On-screen buttons use movement relative to camera; Collect targets the nearest core in interaction range. Controls are only shown on touch-enabled clients; existing Roblox defaults/keyboard/gamepad input remain usable on non-mobile devices.
- **Persistence fallback**: Studio "API Services disabled" or unavailable DataStore access uses an in-memory profile for the session and logs a friendly notice, without breaking gameplay or purchases' local no-op behavior.
- **Monetization IDs/prices**: Actual Robux prices and real product/gamepass IDs are configured later by the owner; placeholders default to 0 and all purchase surfaces are no-op/disabled until real IDs are set. All items are fixed-value and transparent, with no random rewards.
- **Existing preservation**: Existing upgrade pads/costs, core rewards (10/35/100), arena geometry/safe zones, collision groups, and menu behavior remain unchanged unless directly affected by the new features above.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of active shifts display a top-center `MM:SS` timer from the configured duration to `00:00`, and settlement fires exactly once at `00:00` with no double payouts or missed shifts.
- **SC-002**: Laser Surge activates within 1 second of remaining time reaching 15 seconds, visibly accelerates all active lasers, and deactivates/reactivates correctly across `+15s Extra Time` extensions.
- **SC-003**: After every shift end, the summary card displays the four required fields for 3 seconds and the next shift starts within 1 second with zero loading screens.
- **SC-004**: Levels 1–4 match their configured laser count/speed profile, shift durations (60/60/55/50 seconds), and deposit targets ($0/$250/$1000/$3000); clearing a target unlocks the next level exactly once and persists across rejoin.
- **SC-005**: 100% of the six persisted fields (`Cash`, `BagLevel`, `SpeedLevel`, `UnlockedLevel`, `BestRoundCash` per level, `WinStreak`) restore accurately after leave/rejoin or restart in a persistence-enabled environment; new players start at documented safe defaults; save retries and Studio fallback produce zero gameplay-blocking errors.
- **SC-006**: Clean streak bonuses follow the +0.25× steps up to 2.0× and reset to 1.0× on every laser hit; personal best per level updates only on improvement; milestones 5/15/30 each pay once per cycle.
- **SC-007**: On touch devices, a player can move in all four directions, jump, and collect a core using only on-screen controls, including multi-touch combinations, with 0 accidental stuck-input or overlap failures; non-touch devices show 0 mobile control elements.
- **SC-008**: Mobile/low-end play disables heavy shadows/non-essential particles and sustains at least 30 FPS average during Levels 3–4 with four lasers and active cores; object/connection counts stay bounded across 10 consecutive auto-reset shifts.
- **SC-009**: All five fixed-value purchase items grant their exact documented effects server-side when configured; duplicate receipts grant 0 extra rewards; IDs set to 0 produce 0 errors and 0 grants; 0 randomized paid rewards exist.
- **SC-010**: The HUD audio mute toggle changes state visually and audibly within 1 interaction and holds for the entire session without affecting other players.
- **SC-011**: A new player can understand and complete a first timed shift (move, collect, deposit, see summary) within 90 seconds of pressing `ENTER HEIST` without external instructions.
- **SC-012**: After 10 consecutive shifts, memory/instance counts remain within a stable bounded range, and leaving/rejoining a server leaves no duplicate GUIs, lasers, timers, prompts, or active connections.
