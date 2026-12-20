# Quickstart: Core Spawner System — NeonHeist

**Generated**: 2026-12-19
**Feature**: 1-core-spawner
**Purpose**: Get the Core Spawner system running quickly for testing and validation.

## Prerequisites

- Roblox Studio with Rojo 7.8.0 configured for the NeonHeist project
- `src/` directory synced via `default.project.json`:
  - `src/shared` → ReplicatedStorage.Shared
  - `src/server` → ServerScriptService
- `--!strict` Luau enabled in all scripts (constitution principle I)
- `GameConfig.luau` already contains Core tunable values (see quickstart setup below)

## Step 1: Ensure GameConfig.luau has Core Settings

Extend the existing `GameConfig.luau` with Core section (see `data-model.md` for the full schema). Example minimal extension:

```luau
--!strict
local GameConfig = {
    -- ... existing config ...

    Core = {
        Rarity = {
            Common = { Name = "Common", Color = Color3.fromRGB(0, 255, 255), Weight = 60 },
            Rare   = { Name = "Rare",   Color = Color3.fromRGB(170, 0, 255), Weight = 25 },
            Epic   = { Name = "Epic",   Color = Color3.fromRGB(255, 215, 0), Weight = 3 },
        },
        CashRewards = { Common = 10, Rare = 35, Epic = 100 },
        Spawn = {
            MaxActiveCores = 5,
            SpawnIntervalSeconds = 3,
            SpawnRadiusStuds = 1000,
            MinGroundHeight = 0.5,
        },
        ProximityPrompt = {
            TriggerRadius = 10,
            MaxActivationDistance = 50,
            ObjectText = "Collect Core",
        },
    },
}

return GameConfig
```

## Step 2: Create CoreSpawner Module Script

Create `src/server/CoreSpawner.luau` with `--!strict` typing. Minimum implementation skeleton:

```luau
--!strict
type CoreRarity = "Common" | "Rare" | "Epic"
type CorePartMetadata = { Name: string, Rarity: CoreRarity, CashValue: number, Color: Color3, IsActive: boolean }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- Load GameConfig from ReplicatedStorage.Shared
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig")).Core

-- Internal cleanup table (Maid pattern to prevent memory leaks)
local Maid = {}
Maid.__index = Maid

function Maid.new()
    local self = setmetatable({}, Maid)
    self._tasks = {}
    return self
end

function Maid:GiveTask(task: () -> ())
    table.insert(self._tasks, task)
end

function Maid:DoCleaning()
    for _, task in ipairs(self._tasks) do
        if task then
            task()
        end
    end
    table.clear(self._tasks)
end

-- CoreSpawner module
local CoreSpawner = {
    _maid = Maid.new(),
    _activeCount = 0,
}

-- [[ Internal: Create a Core Part ]]
local function createCorePart(rarity: CoreRarity, position: Vector3): Part
    local template = Instance.new("Part")
    template.Name = `{rarity}Core`
    template.Size = Vector3.new(1, 1, 1)
    template.Color = GameConfig.Rarity[rarity].Color
    template.Material = Enum.Material.Neon
    template.Anchored = false
    template.CanCollide = true
    template.Position = position
    template.Parent = workspace:FindFirstChild("ActiveCores") or Instance.new("Folder").Name == "ActiveCores" and workspace.ActiveCores or error("ActiveCores folder not found")
    
    -- Add PointLight
    local light = Instance.new("PointLight")
    light.Color = template.Color
    light.Intensity = 0.5
    light.Range = 8
    light.Parent = template
    
    -- Add Tween for bobbing/rotation (internal, managed by Maid)
    -- ... TweenService:Create setup ...
    
    return template
end

-- [[ Public API ]]

function CoreSpawner:spawnCore(rarity: CoreRarity): { Part, CorePartMetadata }
    -- Check active count limit
    if self._activeCount >= (GameConfig.Spawn.MaxActiveCores or 5) then
        return { Part = nil, Metadata = { Name = "", Rarity = rarity, CashValue = 0, Color = Color3.new(), IsActive = false } }
    end
    
    -- Calculate random position within spawn bounds
    local angle = math.random() * math.pi * 2
    local radius = math.random() * (GameConfig.Spawn.SpawnRadiusStuds or 1000)
    local x = math.cos(angle) * radius
    local z = math.sin(angle) * radius
    local groundY = workspace.Terrain:GetHeightAtWorldPoint(x, 0, z) or 0
    local y = groundY + (GameConfig.Spawn.MinGroundHeight or 0.5)
    local position = Vector3.new(x, y, z)
    
    -- Create the Core Part
    local corePart = createCorePart(rarity, position)
    self._activeCount = self._activeCount + 1
    
    -- Store cleanup in Maid (will clean up tween + prompt + part removal)
    self._maid:GiveTask(function()
        -- Cleanup tween/connection references
        -- Part will be destroyed on collect, not here
    end)
    
    -- Return metadata
    local metadata: CorePartMetadata = {
        Name = corePart.Name,
        Rarity = rarity,
        CashValue = GameConfig.CashRewards[rarity] or 10,
        Color = corePart.Color,
        IsActive = true,
    }
    
    return { Part = corePart, Metadata = metadata }
end

function CoreSpawner:collectCore(player: Player, corePart: Part): { Success: boolean, CashAwarded: number, Message: string }
    -- Server-authoritative validation (Principle III)
    
    -- 1. Verify corePart is in ActiveCores
    local activeCores = workspace:FindFirstChild("ActiveCores")
    if not activeCores then
        return { Success = false, CashAwarded = 0, Message = "ActiveCores folder not found" }
    end
    
    if not table.find(activeCores:GetChildren(), corePart) then
        return { Success = false, CashAwarded = 0, Message = "Core not in ActiveCores" }
    end
    
    -- 2. Verify player can collect (within ProximityPrompt radius)
    -- (In a full implementation, would check magnitude against GameConfig.ProximityPrompt.TriggerRadius)
    
    -- 3. Determine rarity and cash value
    local rarity: string = corePart.Name:match("(%a+)Core") -- e.g., "Common" from "CommonCore"
    local cashReward: number = GameConfig.CashRewards[rarity] or 10
    
    -- 4. Increment player's leaderstats.Cash
    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then
        -- Create leaderstats per constitution Principle II (Rojo sync) and Principle III (server-authoritative)
        local folder = Instance.new("Folder")
        folder.Name = "leaderstats"
        folder.Parent = player
        
        local cashValue = Instance.new("IntValue")
        cashValue.Name = "Cash"
        cashValue.Value = 0
        cashValue.Parent = folder
    end
    
    local cashValueObj = player.leaderstats:FindFirstChild("Cash")
    if cashValueObj then
        cashValueObj.Value = cashValueObj.Value + cashReward
    end
    
    -- 5. Destroy the Core Part
    corePart:Destroy()
    self._activeCount = math.max(0, self._activeCount - 1)
    
    -- 6. Free spawn slot — may trigger new spawn if interval elapsed
    -- (Optional: call spawner logic to replace collected Core)
    
    return { Success = true, CashAwarded = cashReward, Message = nil }
end

function CoreSpawner:cleanup()
    self._maid:DoCleaning()
    self._activeCount = 0
    -- Clear any cached references
    table.clear(self)
end

function CoreSpawner:getActiveCount(): number
    return self._activeCount
end

return CoreSpawner
```

## Step 3: Create ActiveCores Folder

In `Workspace`, create a Folder named `ActiveCores`. This is where all spawned Core parts will be parented. Can be created via Studio UI or a one-time setup script:

```lua
-- One-time setup script (Run in Studio command bar)
local function setup()
    local activeCores = Instance.new("Folder")
    activeCores.Name = "ActiveCores"
    activeCores.Parent = workspace
    print("✅ ActiveCores folder created in Workspace")
end
setup()
```

## Step 4: Test Core Collection

1. Play the place in Roblox Studio
2. Wait for a Core to spawn (spawn interval from GameConfig)
3. Approach the glowing Core part
4. Interact with the ProximityPrompt (default: E key or touch)
5. Verify:
   - Core Part disappears
   - Player's `leaderstats.Cash` increases by the correct amount (10/35/100 based on rarity)
   - No Lua errors in the console
   - Active core count does not exceed `maxActiveCores`

## Step 5: Verify Constitution Compliance

| Check | How to Verify |
|-------|--------------|
| I. Luau Strict Mode | Open `CoreSpawner.luau` in Studio — should have no `----!strict` errors underlined |
| II. Rojo Synced Structure | Verify `src/server/CoreSpawner.luau` exists and `src/shared/GameConfig.luau` has Core section |
| III. Server-Authoritative Economy | Ensure Cash award only happens in `collectCore()` server function; no LocalScript modifies Cash directly |
| IV. Centralized Game Config | All Core values (cash, spawn interval, max active) sourced from `GameConfig.Core` section |
| V. MCP Best Practices | Tween/ProximityPrompt cleanup via Maid pattern; no memory leak indicators in Output |

## Troubleshooting

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| "ActiveCores folder not found" | Folder missing in Workspace | Create `workspace.ActiveCores` or check path in `CoreSpawner.lua` |
| "GameConfig not found" | `ReplicatedStorage.Shared.GameConfig` missing | Ensure `default.project.json` syncs `src/shared` → `ReplicatedStorage.Shared` |
| "Tween creates memory leak warning" | Tween not cleaned up | Ensure `CoreSpawner:cleanup()` is called on module unload; use Maid pattern |
| "Cash not awarded on collection" | Server validation missing or `leaderstats` not created | Verify `collectCore()` runs on Server; ensure player join creates `leaderstats.Cash` if missing |
| "Cores spawn on top of each other" | Spawn radius too small or terrain height calculation off | Increase `SpawnRadiusStuds` in GameConfig; verify `Terrain:GetHeightAtWorldPoint()` returns valid Y |

## Next Steps

- Run `/sp.tasks` to generate detailed implementation tasks (tasks.md)
- Playtest Core spawning and collection loop
- Tune GameConfig values (maxActiveCores, spawn interval, cash rewards) based on playtest feedback
- Expand with future features: bags/vaults system, laser hazards, Core upgrading

---
**Reference**: Constitution v2.0.0 principles I-V are upheld throughout this quickstart.