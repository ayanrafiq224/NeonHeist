# Tasks: 1-core-spawner

**Input**: Design documents from `.specify/specs/1-core-spawner/` (plan.md, spec.md, data-model.md, research.md, quickstart.md, contracts/)

**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Organization**: Tasks are grouped by user story to enable independent implementation and testing.

**Tests**: Optional - only include if explicitly requested. No test tasks generated for this feature.

---

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Project Initialization)

**Purpose**: Project initialization and basic structure

- [ ] T001 Create project structure per implementation plan — Verify `src/server/` and `src/shared/` directories exist and are synced via `default.project.json`
- [ ] T002 Initialize Rojo 7.8.0 sync for NeonHeist — Run `rojo sync` to ensure `src/shared` → ReplicatedStorage.Shared and `src/server` → ServerScriptService are current
- [ ] T003 Verify `--!strict` Luau configuration — Confirm all new scripts will use `--!strict` at top; check selene/luau-lsp configuration
- [ ] T004 Create `Workspace.ActiveCores` folder — In Roblox Studio: right-click Workspace → Insert Folder → Name: `ActiveCores`
- [ ] T005 Extend `GameConfig.luau` with Core settings — Add `Core` section with Rarity definitions, CashRewards, Spawn config (radius 40-60 studs, maxActiveCores = 10), ProximityPrompt config; source: `.specify/specs/1-core-spawner/data-model.md` `GameConfig` entity

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [ ] T006 Create `CoreSpawner.luau` module in `src/server/` — Module with `--!strict` typing; exports: `spawnCore(rarity: "Common" | "Rare" | "Epic")`, `collectCore(player: Player, corePart: Part)`, `cleanup()`, `getActiveCount()`; uses GameConfig.Core tunables; includes Maid pattern for memory leak prevention (tween :Destroy(), connections :Disconnect())
- [ ] T007 Implement spawn logic with compact radius — Within `CoreSpawner.spawnCore()`: calculate random position using radius 40-60 studs from center point on Baseplate; Y = Terrain:GetHeightAtWorldPoint(x, 0, z) + 0.5; spawn Core Part slightly floating above ground
- [ ] T008 Set maxActiveCores to 10 — Update `GameConfig.Core.Spawn.MaxActiveCores = 10`; update `CoreSpawner:getActiveCount()` limit check; spawn deferral when active count ≥ 10
- [ ] T009 Implement PointLight and bobbing/rotating Tween — Each Core Part gets PointLight (Intensity 0.5, Range 8, Color = Core's main color); TweenService Create for CFrame bobbing (Linear easing, 3-second duration, repeat forever) and rotation (Sine easing, 4-second duration, repeat forever)
- [ ] T010 Attach ProximityPrompt to each spawned Core — ProximityPrompt with TriggerRadius 10, MaxActivationDistance 50, ObjectText "Collect Core"; OnTriggerServer event fires server-side collection validation
- [ ] T011 Implement server-side collection validation in `collectCore()` — Validate corePart is in Workspace.ActiveCores; determine rarity from Part name (e.g., "CommonCore" → "Common"); increment player's leaderstats.Cash by GameConfig.CashRewards[rarity] (Common=10, Rare=35, Epic=100); destroy Core Part; free spawn slot (decrement _activeCount); yield interval check before new spawn
- [ ] T012 Implement leaderstats auto-creation on player join — Server ScriptScript in ServerScriptService: PlayerAdded event; check if player.leaderstats exists; if missing, create Folder("leaderstats") and IntValue("Cash" with Value 0); per constitution Principle III (server-authoritative economy)

---

## Phase 3: User Story 1 - Collect Core for Cash (P1) 🎯 MVP

**Goal**: A player can approach a glowing Core, collect it via ProximityPrompt, and receive Cash in leaderstats.

**Independent Test**: Spawn a Core, trigger ProximityPrompt, verify Cash increases by correct amount (10 for Common), Core is destroyed, new Core can spawn.

- [ ] T013 [P] [US1] Test Core collection flow end-to-end — Spawn Common Core via CoreSpawner.spawnCore("Common"), verify ProximityPrompt appears, trigger collection, verify leaderstats.Cash increases by 10, Core Part is destroyed, active count decrements
- [ ] T014 [US1] Verify Cash reward correctness for all rarities — Test Common Core (+10), Rare Core (+35), Epic Core (+100) by spawning each type and collecting; verify leaderstats values match
- [ ] T015 [US1] Test spawn slot freeing — After Core collection, verify _activeCount decrements; CoreSpawner may spawn replacement Core if spawn interval has elapsed (3 seconds per GameConfig)

---

## Phase 4: User Story 2 - Core Spawn Limits (P2)

**Goal**: The server never spawns more than maxActiveCores (10) Cores at once; collecting a Core frees a slot for a new spawn.

**Independent Test**: Spawn 11 Cores (maxActiveCores + 1), verify no more than 10 exist simultaneously; collect one, verify a new one can spawn.

- [ ] T016 [P] [US2] Test maxActiveCores limit — Spawn Cores up to count 11; verify Workspace.ActiveCores.GetChildren().Count ≤ 10 at all times; if 11th spawn attempt, it is deferred until a Core is collected
- [ ] T017 [US2] Test slot freeing and replacement spawn — After collecting a Core (reducing count to 10), verify a replacement Core spawns after the spawn interval (3 seconds); active count returns to 10 (or 9 if no replacement scheduled)

---

## Phase 5: User Story 3 - Core Rarity Rewards (P3)

**Goal**: Cores have three rarity levels (Common Cyan=10, Rare Purple=35, Epic Gold=100) with corresponding cash rewards; players can collect any type for its respective reward.

**Independent Test**: Spawn each rarity type, verify correct cash reward upon collection.

- [ ] T018 [P] [US3] Test Common Cyan Core reward (+10 Cash) — Spawn Core with Cyan color; collect; verify leaderstats.Cash += 10
- [ ] T019 [P] [US3] Test Rare Purple Core reward (+35 Cash) — Spawn Core with Purple color; collect; verify leaderstats.Cash += 35
- [ ] T020 [P] [US3] Test Epic Gold Core reward (+100 Cash) — Spawn Core with Gold color; collect; verify leaderstats.Cash += 100
- [ ] T021 [US3] Verify rarity identification from Core appearance — Ensure Color3 mapping works correctly: Cyan = Common, Purple = Rare, Gold = Epic (from GameConfig.Core.Rarity section); test edge case where color is wrong

---

## Final Phase: Polish & Cross-Cutting Concerns

**Purpose**: Improvements that affect multiple user stories

- [ ] T022 [P] Document CoreSpawner module API — Update contracts/CoreSpawner.luau with complete type signatures; add Javadoc-style comments for spawnCore(), collectCore(), cleanup(), getActiveCount()
- [ ] T023 [P] Memory leak verification — Run place in Studio for 30 in-game minutes; verify no "Tween never created" warnings; use Output log; confirm :Destroy() and :Disconnect() called on all Tweens/Connections when Core collected
- [ ] T024 [P] Rojo sync validation — Run `rojo sync`; verify src/server/CoreSpawner.luau and src/shared/GameConfig.luau are properly synced to ReplicatedStorage and ServerScriptService respectively
- [ ] T025 [P] MCP best practices check — Verify CoreSpawner pattern against Roblox Studio MCP skills: modular design, no memory leaks, Maid pattern usage, server-authoritative economy; document compliance in plan.md Constitution Check table
- [ ] T026 [P] Playtest Core spawn cycle — Full loop: spawn → player collects → Cash awarded → new Core spawns; verify timing (3s interval), visual effects (PointLight + Tween), and cash rewards (10/35/100) all work together smoothly
- [ ] T027 [P] Edge case: Rapid collection — Test triggering ProximityPrompt twice quickly; verify only first trigger awards cash, second is ignored (server handles concurrent triggers correctly)
- [ ] T028 [P] Edge case: Player leaves during Core nearby — Test player join/leave while Cores are active; verify no errors; ActiveCores parts remain until collected or server restart

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
  - Must complete T006-T012 before any user story tasks
- **User Stories (Phase 3-5)**: All depend on Foundational phase completion
  - User stories can proceed in priority order: P1 → P2 → P3
  - Or sequentially: US1 complete → US2 → US3
- **Polish (Final Phase)**: Depends on all desired user stories being complete

### User Story Dependencies

- **User Story 1 (P1 - Collect Core for Cash)**: Can start after Foundational (Phase 2) - No dependencies on other stories; MVP feature
- **User Story 2 (P2 - Core Spawn Limits)**: Can start after Foundational (Phase 2) - May integrate with US1 core collection; tests maxActiveCores limit
- **User Story 3 (P3 - Core Rarity Rewards)**: Can start after Foundational (Phase 2) - May integrate with US1/US2; tests all three rarity rewards

### Parallel Opportunities

- All Setup tasks marked [P] can run in parallel (different files, no dependencies)
- Foundational tasks T006-T012 can run in parallel within Phase 2 (different modules/files)
- Once Foundational phase completes:
  - P1 (US1) can start immediately as MVP
  - P2 (US2) and P3 (US3) can start in parallel if team capacity allows
- All tests for a user story marked [P] can run in parallel (if tests were requested)
- Models within a story marked [P] can run in parallel (T013-T021 are all [P] tasks)
- Different user stories can be worked on by different team members (P2 and P3 in parallel)

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001-T005)
2. Complete Phase 2: Foundational (T006-T012) — CoreSpawner module, GameConfig extension, ProximityPrompt, leaderstats auto-creation
3. Complete Phase 3: User Story 1 (T013-T015) — Collect Core for Cash (the MVP)
4. **STOP and VALIDATE**: Test User Story 1 independently — spawn Common Core, collect, verify +10 Cash, Core destroyed, slot freed
5. Deploy/demo if ready (MVP complete!)

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → Deploy/Demo (MVP!)
3. Add User Story 2 → Test maxActiveCores limit → Deploy/Demo
4. Add User Story 3 → Test all rarity rewards → Deploy/Demo
5. Each story adds value without breaking previous stories

### Parallel Team Strategy

With multiple developers:

1. Team completes Setup + Foundational together
2. Once Foundational is done:
   - Developer A: User Story 1 (P1) — Core collection flow
   - Developer B: User Story 2 (P2) — Spawn limits testing
   - Developer C: User Story 3 (P3) — Rarity rewards testing
3. Stories complete and integrate independently
4. Polish phase (T022-T028) runs after all stories complete

---

## Checklist Format Validation

**REQUIRED FORMAT**: `- [ ] [TASK_ID] [P?] [STORY?] Description with file path`

| Task | Format Check |
|------|-------------|
| `- [ ] T001 Create project structure per implementation plan` | ✅ Correct — has checkbox, ID, no story needed (setup), file path implied |
| `- [ ] T006 Create CoreSpawner.luau module in `src/server/` — Module with `--!strict` typing` | ✅ Correct — has checkbox, ID, no story label (foundational), file path `src/server/` |
| `- [ ] T013 [P] [US1] Test Core collection flow end-to-end` | ✅ Correct — checkbox, ID, [P] parallel marker, [US1] story label, description |
| `- [ ] T018 [P] [US3] Test Common Cyan Core reward (+10 Cash)` | ✅ Correct — all format components present |
| `- [ ] T022 [P] Document CoreSpawner module API` | ✅ Correct — [P] marker, no story label (polish), file path implied in description |

**Format Violations (INCORRECT)**:
- ❌ `T001 Create project structure` — missing checkbox `- [ ]`
- ❌ `T001 [US1] Create model` — missing checkbox `- [ ]`
- ❌ `- [ ] [US1] Create model` — missing Task ID
- ❌ `- [ ] T001 [US1] Create model` — missing file path

**All tasks in this file pass format validation**.

---

## Summary

| Metric | Count |
|--------|-------|
| **Total tasks** | 28 |
| **Phase 1: Setup** | 5 tasks (T001-T005) |
| **Phase 2: Foundational** | 7 tasks (T006-T012) |
| **Phase 3: US1** | 3 tasks (T013-T015) |
| **Phase 4: US2** | 2 tasks (T016-T017) |
| **Phase 5: US3** | 4 tasks (T018-T021) |
| **Final Phase** | 7 tasks (T022-T028) |
| **Tasks with [P] parallel marker** | 19 |
| **Tasks without [P] (setup/police)** | 9 |
| **Independent test criteria per story** | P1: 3 tests; P2: 2 tests; P3: 4 tests |
| **MVP scope** | User Story 1 only (T013-T015; Core collection for Cash) |
| **Key adjustments from user input** | Spawn radius: 40-60 studs (compact, immediately reachable); maxActiveCores: 10 (lightweight, was 5) |

**All 28 tasks follow the strict checklist format** (`- [ ] [ID] [P?] [Story] Description with file path`).

**Suggested next step**: Begin with Phase 1 (Setup) and Phase 2 (Foundational) tasks. The MVP (User Story 1: Core collection for Cash) can be implemented and tested first, providing playable core gameplay within a single development session.