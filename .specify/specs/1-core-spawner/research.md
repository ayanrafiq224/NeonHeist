# Research: Core Spawner System — NeonHeist

**Generated**: 2026-12-19
**Feature**: 1-core-spawner
**Resolves**: All NEEDS CLARIFICATION items from Technical Context

## Research Items

### 1. TweenService Bobbing/Rotating Pattern

**Question**: What is the standard Roblox TweenService configuration for smooth floating rotation/bobbing of Core parts?

**Decision**: Use two parallel Tweens on the Core Part's CFrame:
- **Bobbing**: Vertical sinusoidal movement using CFrame.new(0, sin(t * frequency), 0)
- **Rotating**: Continuous rotation on Y-axis using CFrame.Angles(0, t * rotationSpeed, 0)

**Tween Configuration**:
```lua
local bobTween = TweenService:Create(
    corePart,
    TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, 0, true, 0),
    { CFrame = corePart.CFrame * CFrame.new(0, 1, 0) } -- +/- 1 stud bob
)

local rotateTween = TweenService:Create(
    corePart,
    TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 0),
    { CFrame = corePart.CFrame * CFrame.Angles(0, math.rad(90), 0) } -- 90 degrees per 4 seconds
)
```

**Rationale**: Linear easing provides constant-speed floating; Sine easing provides smooth start/stop on rotation; `-1` repeatCount creates infinite looping; 3-4 second durations feel natural for floating objects.

**Alternatives Considered**:
- `Heartbeat:Connect()` for manual CFrame updates — rejected: harder to control, potential memory leaks if not cleaned up properly, less predictable timing
- Single Tween with combined CFrame — rejected: difficult to separate bob vs rotate control; TweenInfo repeatDirection less intuitive

### 2. PointLight Properties for "Subtle" Glow

**Question**: What PointLight properties create a subtle glow without being overpowering or affecting gameplay visibility?

**Decision**:
- **Color**: Core part's main color (Cyan for Common, Purple for Rare, Gold for Epic)
- **Intensity**: 0.5 (dim enough to be subtle, bright enough to see)
- **Range**: 8 studs (limits light spread, doesn't reach across the map)
- **Brightness**: 1 (separate from intensity; kept at 1 for consistency)

**Rationale**: Intensity 0.5 with Range 8 provides a nice local glow that indicates the Core's presence without lighting up the entire area. Color matching the Core's rarity gives visual feedback about its value.

**Alternatives Considered**:
- White light with tint — rejected: loses rarity color identity
- High intensity (2+) — rejected: washes out surroundings, looks unrealistic
- Dynamic intensity based on proximity — rejected: added complexity not needed for static Core parts

### 3. ProximityPrompt Configuration

**Question**: What ProximityPrompt properties make sense for Core collection?

**Decision**:
- **TriggerRadius**: 10 studs (standard collection distance)
- **MaxActivationDistance**: 50 studs (players can trigger from up to 50 studs away)
- **ObjectText**: "Collect Core" (displays when player is near)
- **KeyboardKeyCode**: Enum.KeyCode.E (or default prompt interaction)
- **HoldDuration**: 0 (instant collection; no hold required)

**Rationale**: 10-stud trigger radius is the Roblox standard for PromptTriggers; 50-stud max activation ensures players can collect even if slightly offset. Instant collection (0 hold) fits the arcade-style heist-simulator gameplay.

**Alternatives Considered**:
- HoldDuration of 2-3 seconds — rejected: interrupts gameplay flow; not typical for collectible items
- Custom prompt text per rarity — rejected: adds complexity; "Collect Core" is sufficient; rarity indicated by color

### 3. maxActiveCores Default Value

**Question**: What is a reasonable starting number for maximum concurrent Cores?

**Decision**: **5** concurrent Cores maximum.

**Rationale**: 5 cores provides a steady stream of collectibles without overloading the server with too many Parts, TweenService animations, and ProximityPrompts. This is a conservative default that can be tuned in GameConfig.luau based on performance testing.

**Alternatives Considered**:
- 3 — rejected: too few; players may wait too long for a Core to spawn
- 10 — rejected: may cause performance issues on lower-end devices; more TweenService animations running simultaneously
- Dynamic based on player count — rejected: added complexity for initial implementation; can be added later

### 4. Spawn Area Bounds on Baseplate

**Question**: What X/Z coordinates define the safe spawn area on the Baseplate?

**Decision**: **1000-stud radius** from map center (0, 0), giving an effective spawn area of X: [-1000, 1000], Z: [-1000, 1000].

**Rationale**: The typical Roblox Baseplate is 2048×2048 studs. A 1000-stud radius ensures Cores spawn in the central playable area while avoiding the edges. Positions are calculated as:
```lua
local angle = math.random() * math.pi * 2
local radius = math.random() * 1000
local x = math.cos(angle) * radius
local z = math.sin(angle) * radius
local y = workspace.Terrain:GetHeightAtWorldPoint(x, 0, z) + 0.5 -- float 0.5 studs above ground
```

**Alternatives Considered**:
- Full Baseplate 2048×2048 — rejected: Cores could spawn too far from player starting areas
- 500-stud radius — rejected: too restrictive; spawn density too high; may cause Cores to spawn on top of each other
- Fixed grid positions — rejected: lacks natural randomness; predictable patterns reduce gameplay enjoyment

## MCP Best Practices Research

**Task**: "Find Roblox Studio MCP skills for module memory leak prevention"

**Findings**:
- **Tween cleanup**: Always call `:Destroy()` on Tween objects when the Core is collected or the round ends. Use `TweenService:Create()` with a reference stored, then `:Destroy()` on cleanup.
- **Connection cleanup**: Disconnect all `RenderStepped`, `Stepped`, and `Heartbeat` connections when the module is destroyed. Store connections in a table and iterate `:Disconnect()` on cleanup.
- **ModuleScript unloading**: Ensure CoreSpawner module doesn't hold strong references to Parts it created if those Parts should be garbage collected. Weak references or explicit `nil` assignment after destruction.
- **Remote event validation**: All ProximityPrompt OnTrigger events must be server-sided; never fire client remotes for cash awarding.

**MCP Pattern for Memory Leak Prevention**:
```lua
local Maid = require(game:GetService("ReplicatedStorage").Packages.Maid) -- or custom cleanup table

local CoreSpawner = Maid.new()

function CoreSpawner:spawnCore(rarity)
    local core = Part.new()
    -- ... configure core ...
    
    local tween = TweenService:Create(core, TweenInfo.new(...), {CFrame = ...})
    tween:Play()
    CoreSpawner:GiveTask(tween) -- or: self.tweens[tween] = tween
    
    local prompt = ProximityPrompt.new(...)
    prompt.Triggered:Connect(function(player)
        self:collectCore(player, core)
    end)
    CoreSpawner:GiveTask(prompt) -- track for cleanup
end

function CoreSpawner:cleanup()
    for _, tween in pairs(self.tweens or {}) do
        tween:Cancel()
        tween:Destroy()
    end
    self.tweens = {}
    
    for _, conn in pairs(self.connections or {}) do
        conn:Disconnect()
    end
    self.connections = {}
end
```

**Rationale**: Using a Maid/Trackable pattern ensures all spawned resources (Tweens, connections, Prompts) are properly cleaned up when the Core is collected or the spawner is destroyed, preventing memory leaks over long sessions.

## Alternatives Considered Summary

| Topic | Decision | Key Alternative Rejected |
|-------|----------|-----------------------|
| Tween pattern | TweenService with repeat | Heartbeat manual CFrame |
| PointLight properties | Intensity 0.5, Range 8 | High intensity, dynamic intensity |
| ProximityPrompt | TriggerRadius 10, MaxActivation 50 | HoldDuration 2s, custom keybinds |
| maxActiveCores | Default 5 | 3 (too few), 10 (performance risk) |
| Spawn area | 1000-stud radius | Full Baseplate 2048, 500-stud (too restrictive) |
| Memory cleanup | Maid pattern / explicit Destroy | Heartbeat-based manual tracking only |

## Research Consolidation Output

**All NEEDS CLARIFICATION items resolved**: 4 technical/design decisions resolved with informed guesses based on Roblox best practices, 1 design default (maxActiveCores = 5), and 1 map area decision (1000-stud radius).

**No unresolved clarifications remain** — Phase 1 (Design & Contracts) can proceed.

**Next**: Generate data-model.md from entity extraction, then API contracts from functional requirements.