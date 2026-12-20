# Feature Specification: 1-core-spawner

**Feature Branch**: `[1-core-spawner]` | **Date**: 2026-12-19 | **Status**: Draft  
**Input**: User description: "Build Step 2 for NeonHeist: the Glowing Core Spawner system.
Requirements:
- Add configurable Core settings in `src/shared/GameConfig.luau` (Common Cyan Core = 10 cash, Rare Purple Core = 35 cash, Epic Gold Core = 100 cash; spawn interval, max active cores, spawn area bounds on the Baseplate).
- Create a server-side `CoreSpawner` module/script in `src/server/` that:
  1. Spawns glowing Neon spherical/octahedral Core parts inside a `Workspace.ActiveCores` folder at random positions within the configured spawn bounds (slightly floating above the ground with a subtle PointLight and bobbing/rotating tween).
  2. Respects `maxActiveCores` so the server never lags.
  3. Attaches a `ProximityPrompt` on each Core so a player can collect it cleanly with server-side validation, destroys the Core, increments the player's `leaderstats.Cash` (create `leaderstats` with `Cash` IntValue on player join if missing), and frees up a spawn slot.
- Keep the code clean, strictly typed (`--!strict`), and ready to expand later with bags, vaults, and laser hazards."

## User Scenarios & Testing

**P1 - Collect Core for Cash**: A player approaches a glowing Core part, interacts with the ProximityPrompt, the Core is destroyed server-side, and their Cash leaderstats value increases by the Core's configured amount. The spawn slot is freed for a new Core to spawn.

**P2 - Core Spawn Limits**: The server never spawns more than `maxActiveCores` Cores at once, preventing performance degradation. When a Core is collected, a new Core may spawn respecting the active limit.

**P3 - Core Rarity Rewards**: Cores have three rarity levels (Common Cyan, Rare Purple, Epic Gold) with corresponding cash rewards (10, 35, 100). Players can collect any Core type for its respective reward.

**Independent Test Verification**:
- P1: Spawn a Core, trigger ProximityPrompt, verify Cash increases by correct amount, Core is destroyed, new Core can spawn.
- P2: Spawn maxActiveCores + 1 Cores, verify no more than maxActiveCores exist simultaneously.
- P3: Spawn each rarity type, verify correct cash reward upon collection.

## Assumptions

- Roblox Luau `--!strict` mode is used for all scripts.
- Rojo project sync is active: `src/shared` → ReplicatedStorage, `src/server` → ServerScriptService.
- ReplicatedStorage.Shared.GameConfig is accessible from server scripts.
- Player.Leaderstats folder is created on join if missing (per existing project constitution).
- Baseplate is the default spawn map with known dimensions for spawn area bounds.

## Functional Requirements

### FR-001: Core Configurability
- **System MUST** allow all Core tuning values to be set in `src/shared/GameConfig.luau`.
- **Configurable values**: Common Cyan Core cash reward (10), Rare Purple Core cash reward (35), Epic Gold Core cash reward (100), spawn interval (seconds), max active cores count, spawn area bounds (minimum/maximum X, Z coordinates on Baseplate).

### FR-002: Core Spawning
- **System MUST** spawn glowing Neon Core parts (spherical or octahedral) inside `Workspace.ActiveCores` folder.
- **Spawn positions**: Random positions within configured spawn bounds, slightly floating above ground (Y = ground height + 0.5 studs).
- **Visual effects**: Each Core has a subtle PointLight and a bobbing/rotating TweenService animation.
- **Spawn interval**: New Cores spawn at the configured interval, respecting `maxActiveCores`.

### FR-003: Core Collection & Cash Award
- **System MUST** attach a `ProximityPrompt` to each spawned Core part.
- **Server-side validation**: When ProximityPrompt is triggered by a player, the server validates the collection.
- **Core destruction**: The Core part is destroyed after valid collection.
- **Cash reward**: Player's `leaderstats.Cash` IntValue increases by the Core's configured cash value (Common: 10, Rare: 35, Epic: 100).
- **Slot freeing**: Collecting a Core frees a spawn slot, allowing a new Core to spawn if interval has passed.

### FR-004: Leaderstats Management
- **System MUST** create `leaderstats` Folder and `Cash` IntValue on player join if missing.
- **Initial value**: Cash starts at 0 (or GameConfig.StartingCash if configured).

### FR-005: Active Core Limit
- **System MUST** respect `maxActiveCores` constraint: server never spawns more than this many Cores simultaneously.
- **Slot management**: When a Core is collected, the spawn slot is freed and may be used for a new Core spawn (if spawn interval has elapsed).

## Success Criteria

### SC-001: Cash Reward Accuracy
- Players receive the correct cash amount when collecting Cores: Common (10) → +10 Cash, Rare (35) → +35 Cash, Epic (100) → +100 Cash.
- **Measurable**: Cash value changes match configured amounts exactly.

### SC-002: Active Core Limit
- The server never has more than `maxActiveCores` Cores active simultaneously.
- **Measurable**: Core count in `Workspace.ActiveCores` ≤ maxActiveCores at all times.

### SC-003: Spawn Area Bounds
- All spawned Cores appear within the configured spawn area bounds on the Baseplate.
- **Measurable**: Core part positions' X and Z coordinates fall within min/max bounds.

### SC-004: Visual Effects
- Each Core has a subtle PointLight and smooth bobbing/rotating tween animation.
- **Measurable**: Core parts have PointLight child and are animated by TweenService.

### SC-005: Leaderstats Auto-Creation
- Player's `leaderstats.Cash` IntValue is created automatically on join if missing.
- **Measurable**: New joining player has `leaderstats.Cash` IntValue with value 0.

### SC-005: Collection Reliability
- ProximityPrompt collection always destroys the Core and awards cash.
- **Measurable**: 100% of valid collections result in Core destruction + cash award.

## Key Entities

### Core Part
- **Type**: Neon spherical or octahedral Part
- **Components**: PointLight (subtle), TweenService-animated CFrame for bobbing/rotation
- **Tags/Folder**: Parented to `Workspace.ActiveCores`
- **Rarity**: Determines cash value (Common/Cyan, Purple/Rare, Gold/Epic)

### CoreSpawner Module
- **Location**: `src/server/CoreSpawner.luau`
- **Responsibilities**: Spawn management, active count tracking, collection validation, slot freeing
- **Exports**: `spawnCore()`, `collectCore(player, corePart)` functions

### GameConfig
- **Location**: `src/shared/GameConfig.luau`
- **Responsibilities**: Centralized tunable values for Core types, cash rewards, spawn parameters
- **Structure**: See GameConfig.luau for current economy config (extended with Core settings)

### Player Leaderstats
- **Folder**: `leaderstats` on Player
- **Value**: `Cash` IntValue
- **Behavior**: Auto-created on join if missing; starts at 0

## Edge Cases

- **No spawn slots available**: If `maxActiveCores` is reached, new spawns are deferred until a Core is collected and a slot frees up.
- **Player leaves while Core is nearby**: Core remains until collected or despawned; no cash awarded for uncollected Cores.
- **Rapid collection**: Server handles concurrent ProximityPrompt triggers correctly (only first trigger awards cash, subsequent triggers are ignored).
- **Server restart**: Active Cores are not persisted; they reset on place reload per Rojo sync cycle.

## Notes

- All scripts use `--!strict` Luau typing.
- Core rarity is determined by appearance (Color/Visuals): Cyan = Common, Purple = Rare, Gold = Epic.
- The CoreSpawner module uses `ReplicatedStorage.Shared.GameConfig` to read tuning values.
- Expansion points for future: bags/vaults system (item storage), laser hazards (damage zones around Cores).