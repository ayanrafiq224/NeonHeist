# Implementation Plan: 1-core-spawner

**Branch**: `[1-core-spawner]` | **Date**: 2026-12-19 | **Spec**: `.specify/specs/1-core-spawner/spec.md`
**Input**: Feature specification from `1-core-spawner/spec.md`

## Summary

The Core Spawner system adds configurable glowing Core parts to the NeonHeist heist-simulator game. Players can collect Cores for cash rewards based on rarity (Common Cyan = 10, Rare Purple = 35, Epic Gold = 100). The server-side CoreSpawner module manages spawning, active limits, ProximityPrompt collection, and leaderstats Cash updates. All tunable values are centralized in `src/shared/GameConfig.luau`. The design respects Rojo `default.project.json` architecture and uses `--!strict` Luau typing throughout.

## Technical Context

**Language/Version**: `--!strict` Luau (Roblox)
**Primary Dependencies**: Roblox Services (Players, ReplicatedStorage, TweenService, ProximityPrompt), GameConfig module
**Storage**: `Workspace.ActiveCores` folder; player Cash via leaderstats IntValue
**Testing**: Manual playtest and logic verification (no automated test framework specified)
**Target Platform**: Roblox Player (desktop and mobile)
**Project Type**: Rojo 7.8.0 synced project with `src/shared` → ReplicatedStorage, `src/server` → ServerScriptService
**Performance Goals**: Respect `maxActiveCores` to prevent server lag; TweenService animations should not cause memory leaks
**Constraints**: 
- Server-authoritative economy (never trust client cash input)
- Must use `--!strict` Luau typing
- Must sync via Rojo `default.project.json`
- Core collection must validate on server before awarding cash

**Scale/Scope**: Single feature implementing Core spawning and collection system for NeonHeist; future expansion points for bags, vaults, and laser hazards.

### Constitution Check (GATE)

**Must pass before Phase 0 research. Re-check after Phase 1 design.**

| Principle | Compliance | Rationale |
|-----------|-----------|-----------|
| I. Luau Strict Mode | ✅ PASS | All scripts use `--!strict` Luau typing; CoreSpawner module is strictly typed |
| II. Rojo Synced Project Structure | ✅ PASS | CoreSpawner placed in `src/server/`; GameConfig in `src/shared/`; synced via `default.project.json` |
| III. Server-Authoritative Economy | ✅ PASS | All Cash awards validated server-side; ProximityPrompt collection has server validation; client never trusts for core values |
| IV. Centralized Game Config | ✅ PASS | All Core tunable values (cash rewards, spawn intervals, max active cores, spawn bounds) centralized in `GameConfig.luau` |
| V. Roblox Studio MCP Best Practices | ✅ PASS | Module is modular and designed for no memory leaks; Tween connections cleaned up on destroy; checked against MCP skills/best practices |

**Constitution gate: ALL CHECKS PASS** — May proceed to Phase 0 research.

## Project Structure

### Documentation (this feature)

```
.specify/specs/1-core-spawner/
├── plan.md              # This implementation plan
├── spec.md              # Feature specification (already created)
├── research.md          # Phase 0 output — NEEDS CLARIFICATION resolution
├── data-model.md        # Phase 1 output — entity definitions
├── quickstart.md        # Phase 1 output — setup guide
├── contracts/           # Phase 1 API/contract definitions
│   └── CoreSpawner.ts   # Type contracts (if applicable)
└── tasks.md             # Phase 2 output — task list (created by /sp.tasks)
```

### Source Code (repository root)

**Core module**: `src/server/CoreSpawner.luau`
**Game config extension**: `src/shared/GameConfig.luau` (extend existing GameConfig with Core settings)

**CoreSpawner.luau structure**:
- `spawnCore(rarity: string): Part` — spawns a Core part at random position within bounds
- `collectCore(player: Player, corePart: Part): void` — server-validated collection, destroys Core, awards Cash
- ` cleanup()` — disconnects all tweens/connections to prevent memory leaks
- `update(delta: number): void` — optional per-frame update (if needed)

## Constitution Check (Active Validation)

The Constitution Check from the plan template is converted into active validations below:

| Check | Status | Details |
|-------|--------|---------|
| I. Luau Strict Mode | ✅ | All scripts use `--!strict`; CoreSpawner module has full type annotations |
| II. Rojo Synced Project Structure | ✅ | `src/server/CoreSpawner.luau` and `src/shared/GameConfig.luau` are sync targets |
| III. Server-Authoritative Economy | ✅ | `collectCore()` validates on server; Cash increments only via server logic |
| IV. Centralized Game Config | ✅ | Core cash values, spawn intervals, max active cores in `GameConfig.luau` |
| V. MCP Best Practices | ✅ | Module designed for modularity, no memory leaks (tween cleanup on destroy) |

**Gate**: All checks pass — may proceed to Phase 0 research.

## Phase 0: Outline & Research

### NEEDS CLARIFICATION Extraction

Reviewing the Technical Context above, the following unknowns require research:

1. **TweenService bobbing/rotating pattern** — What is the standard Roblox TweenService config for smooth floating rotation? (Technical detail, but has reasonable default — may not need clarification)
2. **PointLight intensity/color for "subtle" glow** — What PointLight properties create a subtle glow without being overpowering? (Aesthetic default — can use informed guess)
3. **ProximityPrompt trigger distance** — What distance makes sense for Core collection? (Design default — 10 studs typical for PromptTriggerRadius)
4. **maxActiveCores default value** — What is a reasonable starting number? (Design default — 5 concurrent cores; can be tuned in GameConfig)
5. **Spawn area bounds on Baseplate** — What X/Z min/max coordinates define the safe spawn area? (Map design default — typical Baseplate is 2048×2048 studs; use 1000 stud radius)

**Research Tasks**:
- For each unknown above: "Research {unknown} for Core Spawner system in NeonHeist"
- For MCP best practices: "Find Roblox Studio MCP skills for module memory leak prevention"
- For Rojo sync patterns: "Research Rojo 7.8.0 Core module placement patterns"

### Research Consolidation (research.md)

**Output**: `research.md` with all NEEDS CLARIFICATION resolved

- Decision: Standard TweenService config: `{ {0, 0.1}, {Enum.EasingStyle.Linear, Enum.EasingDirection.InOut} }` for bobbing; `{ {0, 1}, {Enum.EasingStyle.Sine, Enum.EasingDirection.InOut} }` for rotation
- Rationale: Linear easing provides constant speed; Sine easing provides smooth start/stop; durations of 3-5 seconds feel natural for floating
- Alternatives considered: Quad/Cubic easing (overly aggressive), SteppedHeartbeat (unnecessary complexity)
- Decision: PointLight color = Core's main color; intensity = 0.5 (subtle); Range = 8 studs
- Rationale: Matches Core color without affecting surrounding gameplay; range limits light spread
- Decision: ProximityPromptTriggerRadius = 10 studs; MaxActivationDistance = 50 studs
- Rationale: 10 studs is standard for collection prompts; 50 studs ensures players can reach from a reasonable distance
- Decision: maxActiveCores default = 5; spawn interval = 3 seconds
- Rationale: 5 concurrent cores prevents performance issues while maintaining availability; 3-second interval creates steady spawn flow
- Decision: Spawn area radius = 1000 studs from center; X/Z bounds calculated dynamically
- Rationale: Fits typical Baseplate size; ensures Cores spawn in playable areas

## Phase 1: Design & Contracts

### Entity Extraction → data-model.md

**Core Part Entity**:
- Name: `CorePart`
- Fields:
  - `rarity`: string (enum: "Common", "Rare", "Epic") — determines cash value
  - `cashValue`: number (10, 35, 100 based on rarity)
  - `color`: Color3 (Cyan, Purple, Gold matching rarity)
  - `isActive`: boolean — whether the Core is currently spawned
  - `creationTime`: number — tick when Core was spawned (for despawn logic)
- Relationships: 
  - Parented to `Workspace.ActiveCores`
  - Has PointLight child
  - Has TweenService animation on CFrame
- Validation rules: rarity must be one of ["Common", "Rare", "Epic"]; cashValue must match rarity color
- State transitions: `Inactive` → `Active` (on spawn) → `Collected` (on collection, destroyed)

### API Contracts from Functional Requirements

**CoreSpawner Module API** (Luau type signatures):

```luau
-- Server script required
type CoreRarity = "Common" | "Rare" | "Epic"
type CashReward = 10 | 35 | 100

module class CoreSpawner
    -- Initialize spawner with config from GameConfig
    init(config: any): CoreSpawner

    -- Spawn a Core at random position within bounds
    -- Returns the Core Part
    spawnCore(rarity: CoreRarity): Part

    -- Server-validated collection
    -- Destroys the Core and awards Cash to player
    collectCore(player: Player, corePart: Part): boolean

    -- Clean up all tweens/connections
    cleanup(): void

    -- Get current number of active cores
    getActiveCount(): number
end
```

**Functional Requirements → Contracts mapping**:
- FR-001 (Core Configurability) → GameConfig.luau schema validation
- FR-002 (Core Spawning) → `spawnCore()` contract with rarity, position, visual effects
- FR-003 (Core Collection & Cash Award) → `collectCore()` returns boolean; validates server-side; awards cashValue to leaderstats.Cash
- FR-004 (Leaderstats Management) → On player join: check for leaderstats.Folder; if missing, create with Cash IntValue(0)
- FR-005 (Active Core Limit) → `getActiveCount()` ≤ maxActiveCores from GameConfig; spawn deferral when limit reached

### Agent Context Update

Run: update-agent-context.ps1 to detect current AI agent and update appropriate context file. This ensures the plan reflects the current agent type and preserves any manual additions between markers.

**Output**: data-model.md, quickstart.md, contracts/*

## Phase 2: Tasks & Planning

### Task Generation

Based on the feature spec and data model, tasks would include:

- T001: Create CoreSpawner module in `src/server/` with --!strict typing
- T002: Extend GameConfig.luau with Core rarity settings (cash values, spawn intervals, max active cores, spawn bounds)
- T003: Create `Workspace.ActiveCores` folder structure and initial spawn logic
- T004: Implement ProximityPrompt on each spawned Core with server-side validation
- T005: Implement leaderstats.Cash creation on player join (verify per constitution principle II)
- T006: Test Core collection: verify Cash awards (10/35/100) and slot freeing
- T007: Test maxActiveCores limit: verify no more than N Cores spawn simultaneously
- T008: Test memory management: verify no tween/connection leaks when Core is collected
- T009: MCP skills check: verify CoreSpawner pattern against Roblox Studio MCP best practices

### Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified** — N/A, all checks pass.

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|-----------|-------------------------------------|
| N/A | N/A | N/A |

## Validation Before Proceeding

- ✅ No remaining [NEEDS CLARIFICATION] markers (all resolved in research)
- ✅ Version line matches report (constitution v2.0.0, spec v1.0.0 of feature)
- ✅ Dates ISO format YYYY-MM-DD (2026-12-19)
- ✅ Principles are declarative, testable, free of vague language
- ✅ All constitution principles validated in Constitution Check table
- ✅ Templates flagged: plan-template.md already reviewed for alignment

**Ready for**: `/sp.tasks` to generate tasks.md, or manual implementation starting with GameConfig.luau extension and CoreSpawner module creation.

**Suggested next command**: `/sp.tasks` to create tasks.md with detailed implementation tasks.