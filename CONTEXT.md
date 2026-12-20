# NeonHeist Session Context

Branch: `006-arena-risk-upgrades` (do not create a new branch).

## Completed changes in this session
- `.gitignore`: added local workflow artifacts:
  - `.git/`, `history/`, `specs/001-*/` through `specs/005-*/`
  - `*.rbxl` was already ignored.
  - `specs/006-arena-risk-upgrades/` remains unignored.
- Spec delta updates in `specs/006-arena-risk-upgrades/spec.md`, `plan.md`, `tasks.md`:
  - Carry tuning: `WeightPenaltyPerCore = 1.0`, `MinWalkSpeed = 9`, `BaseWalkSpeed = 16`, `MaxBagSize = 5`.
  - Effective speed formula: `max(9, 16 + 4 * speedLevel - 1.0 * BagCount)`.
  - SecurityLasers: 4 symmetric red Neon beams; added `Laser4` (West-side) at `X = -32`, `Y = 3`, `Z` from `-34` to `34`.
  - Hud bugfix accepted behavior: both `CASH: $X` and `BAG: X/Y` visible and updating live after `ENTER HEIST`, with `MaxBagSize` fallback to `GameConfig.Core.Carry.MaxBagSize`.
- `src/shared/GameConfig.luau`:
  - `Core.Carry.WeightPenaltyPerCore = 1.0`, `Core.Carry.MinWalkSpeed = 9`.
  - `SecurityLasers.BeamCount = 4`.
  - Added `BeamPaths[4]`:
    ```lua
    {
      Name = "Laser4",
      StartPosition = Vector3.new(-32, 3, -34),
      EndPosition = Vector3.new(-32, 3, 34),
    }
    ```
- `src/client/Hud.client.luau`:
  - Added `fallbackMaxBagSize = GameConfig.Core.Carry.MaxBagSize`.
  - Made cash and bag labels explicitly visible; panel `ClipsDescendants = false`.
  - `refreshValues()` falls back to `GameConfig.Core.Carry.MaxBagSize` when `leaderstats.MaxBagSize` is missing or invalid.
  - Added `isStatName`, `player.DescendantAdded/DescendantRemoving` rebind for late `MaxBagSize` replication.
  - `updateVisibility()` calls `rebindLeaderstats()` when HUD becomes visible after menu.
- `src/server/DepositZone.luau` was checked and already creates/syncs `leaderstats.MaxBagSize`; no edit needed.
- Verification:
  - All `src/**/*.luau` files start with `--!strict` and are UTF-8 without BOM.
  - `default.project.json` unchanged.
  - Rojo build succeeded: `.\rojo.exe build default.project.json -o neonheist.rbxl` -> `Built project to neonheist.rbxl`.

## Root cause reported for BAG HUD bug
`Hud.client.luau` only bound `leaderstats.MaxBagSize` if present at bind time, lacked explicit `GameConfig.Core.Carry.MaxBagSize` fallback, late-arrival rebind, and refresh when shown after `ENTER HEIST`.

## Constraints / reminders
- Do NOT read `history/` or old specs `001-005`.
- Keep `--!strict`, valid Roblox APIs, UTF-8 without BOM, and `default.project.json` unchanged.
- Server modules wired in `src/server/init.server.luau` via `require(script:WaitForChild(...))`; no `script.Parent`.
- Keep `CoreSpawner.luau` behavior and `default.project.json` unchanged.
- Existing economy rewards: 10 / 35 / 100; spawn radius 50; base bag 5; collision groups Characters/Walls/Obstacles; four invisible 16x4 barriers.

## Recent tool/results notes
- Checklist `specs/006-arena-risk-upgrades/checklists/requirements.md` has 0 incomplete items.
- PowerShell script execution is blocked by execution policy; avoid sourcing `.ps1` directly unless bypassing policy.
- `rojo.exe` builds successfully from repo root.
