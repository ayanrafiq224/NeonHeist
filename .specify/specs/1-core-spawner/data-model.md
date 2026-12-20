# Data Model: Core Spawner System — NeonHeist

**Generated**: 2026-12-19
**Feature**: 1-core-spawner
**Based on**: Feature spec `.specify/specs/1-core-spawner/spec.md`

## Entity: CorePart

| Field | Type | Description | Default | Validation |
|-------|------|-------------|---------|------------|
| `Name` | string | Part name — includes rarity identifier | e.g., `"CommonCore"`, `"RareCore"`, `"EpicCore"` | Must be set on creation |
| `Size` | Vector3 | Part dimensions | `Vector3.new(1, 1, 1)` (scale: 1×1×1 studs) | Must be positive values |
| `Color` | Color3 | Core color based on rarity | Cyan (Common), Purple (Rare), Gold (Epic) | Must match rarity enum |
| `Rarity` | string | Core rarity tier | `"Common"` | Must be one of: `"Common"`, `"Rare"`, `"Epic"` |
| `CashValue` | number | Cash awarded on collection | 10 (Common), 35 (Rare), 100 (Epic) | Must match rarity: Common→10, Rare→35, Epic→100 |
| `IsActive` | boolean | Whether the Core is currently spawned and collectible | `true` when spawned; `false` after collection | Read-only after spawn |
| `CreationTick` | number | Roblox tick when Core was spawned | `tick()` | Used for despawning logic if needed |
| `Position` | Vector3 | World position where Core spawned | Set at spawn time; `Vector3.new(x, y, z)` | Must be within spawn bounds |

### Relationships

- **Parent**: `Workspace.ActiveCores` — Folder in Workspace containing all active Core parts
- **Children**: 
  - `PointLight` — Provides glow effect; color matches Core's Color property
  - `TweenController` — (internal) ModuleScript reference for managing CFrame animations (not a Part child; managed by CoreSpawner module)

### Validation Rules

| Rule | Description | Enforcement |
|------|-------------|-------------|
| `Rarity ∈ {"Common", "Rare", "Epic"}` | Rarity must be one of the three tiers | Checked in `CoreSpawner.spawnCore()` before creating Part |
| `CashValue matches rarity` | CashValue must correspond to rarity: Common=10, Rare=35, Epic=100 | Enforced by GameConfig.luau lookup; CoreSpawner reads from config |
| `Color matches rarity` | Color must be Cyan (Common), Purple (Rare), Gold (Epic) | Set from GameConfig when CorePart is created |
| `Position within spawn bounds` | X and Z must be within ±1000 studs from center; Y = terrain height + 0.5 | Validated in `CoreSpawner.spawnCore()` using `Workspace.Terrain:GetHeightAtWorldPoint()` |
| `Part.Anchored = false` | Cores should not be anchored; physics-enabled for collection | Set automatically in spawn logic |
| `CanCollide = true` | Core should be collectible via Touch/interaction | Set automatically; ProximityPrompt handles collection regardless of Collide |

### State Transitions

| State | Conditions | Actions |
|-------|-----------|---------|
| `Inactive` | Core not yet spawned; or Core just collected and marked for removal | No Part in Workspace.ActiveCores; may be in ReplicatedStorage awaiting reuse |
| `Active` | Core Part is in Workspace.ActiveCores; CanCollect = true | Player can interact via ProximityPrompt; TweenService animations running; PointLight enabled |
| `Collected` | ProximityPrompt triggered server-side; Core validation passed | Core Part destroyed; Player's leaderstats.Cash incremented by CashValue; Spawn slot freed; New Core may spawn if interval elapsed |

### CorePart Lifecycle

```
               +-----------+   spawnCore()   +-----------+
               |  Inactive |  -------------> |   Active    |
               | (not in    |  (server)       | (in        |
               |  ActiveCores)                                     Workspace)|
               +-----------+               +-----------+
                        |                                  |
                        | collectCore()                  | Core destroyed
                        |  (server-validated)            |
                        v                                  v
               +-----------+               +-----------+
               | Collected | <------------ |    Gone     |
               | (awarded) |   cash +      | (Part      |
               |  slot)    |   freed       |  destroyed) |
               +-----------+               +-----------+
```

## Entity: GameConfig Core Settings

Extension to existing `GameConfig.luau` adding Core tunable values:

```luau
--!strict
local GameConfig = {}

-- Existing config values (truncated)
GameConfig.StartingCash = 0
GameConfig.PassiveTickSeconds = 1
GameConfig.ArenaSpawnInterval = 15

-- *** Core Spawner Tunables (NEW) ***
type CoreRarity = "Common" | "Rare" | "Epic"

GameConfig.Core = {
    Rarity = {
        Common = {
            Name = "Common",
            Color = Color3.fromRGB(0, 255, 255), -- Cyan
            CashPerSec = 0, -- Not used for Cores directly; cash reward on collection
            Weight = 60, -- Spawn weight/rarity probability
        },
        Rare = {
            Name = "Rare",
            Color = Color3.fromRGB(170, 0, 255), -- Purple
            CashPerSec = 0,
            Weight = 25,
        },
        Epic = {
            Name = "Epic",
            Color = Color3.fromRGB(255, 215, 0), -- Gold
            CashPerSec = 0,
            Weight = 3,
        },
    },

    -- Cash rewards for collecting each rarity
    CashRewards = {
        Common = 10,
        Rare = 35,
        Epic = 100,
    },

    -- Spawn configuration
    Spawn = {
        MaxActiveCores = 5,
        SpawnIntervalSeconds = 3,
        SpawnRadiusStuds = 1000, -- radius from map center on Baseplate
        MinGroundHeight = 0.5, -- studs above ground (Y offset)
    },

    -- ProximityPrompt configuration
    ProximityPrompt = {
        TriggerRadius = 10, -- studs; distance at which prompt becomes active
        MaxActivationDistance = 50, -- studs; max distance player can be and still trigger
        ObjectText = "Collect Core", -- display text above prompt
    },
}

return GameConfig
```

## Entity: PlayerLeaderstats

| Field | Type | Description | Default |
|-------|------|-------------|---------|
| `FolderName` | string | `"leaderstats"` — Roblox convention | `"leaderstats"` |
| `CashValue` | IntValue | Player's current cash balance | `0` |
| `AutoCreate` | boolean | Whether to auto-create on player join if missing | `true` (constitution principle II compliance) |

**Behavior**: 
- On player join, server checks if `leaderstats` Folder exists on Player
- If missing, creates `leaderstats` Folder and `Cash` IntValue with value `0`
- If present, respects existing Cash value (no reset)
- All Cash modifications go through server-side `CoreSpawner.collectCore()` validation

## Summary

- **3 entity types** defined: CorePart, GameConfig (Core section), PlayerLeaderstats
- **7 validation rules** ensure data integrity
- **3 state transitions** model Core lifecycle (Inactive → Active → Collected/Gone)
- **Cash reward mapping** ties rarity to monetary value (10/35/100)
- **Constitution compliance**: Auto-leaderstats creation per Principle III (server-authoritative economy) and Principle II (Rojo-synced structure)

**Output**: data-model.md ready for Phase 1 contract generation.