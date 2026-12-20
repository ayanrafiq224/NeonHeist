# NeonHeist Development Guidelines

Auto-generated from all feature plans. Last updated: 2026-12-19

## Active Technologies
- Luau (`--!strict`) on Roblox Studio / Roblox server runtime + Roblox engine classes and services (`ProximityPrompt`, `BasePart.Touched`, `TweenService`, `PointLight`, `Workspace:Raycast`, `ReplicatedStorage`, `Players`, `Instance`, `IntValue`); `src/shared/GameConfig.luau`; `src/server/CoreSpawner.luau`; new `src/server/DepositZone.luau`; Rojo 7.8.0 sync via `default.project.json` (003-core-heist-loop)
- `ReplicatedStorage.Shared.GameConfig` for tunables; runtime `Workspace.ActiveCores` folder and `Workspace.DepositZone` Part; server-side per-player carry table in `DepositZone.luau`; `leaderstats.Cash` and `leaderstats.BagCount` IntValues; no persistent database storage (003-core-heist-loop)
- Luau (`--!strict`) on Roblox Studio / Roblox server and client runtimes + Roblox services and classes: `Lighting`, `Atmosphere`, `BloomEffect`, `TweenService`, `Players`, `ScreenGui`, `CanvasGroup`, `TextLabel`, `TextButton`, `UIStroke`, `Camera`, `Humanoid`, `Part`; existing `GameConfig`, `CoreSpawner`, `DepositZone`; Rojo 7.8.0 via `default.project.json` (004-neon-environment-menu)
- No persistence. Runtime tunables live in `ReplicatedStorage.Shared.GameConfig`; environment state lives in `Lighting` and `Workspace` instances; menu state lives per-client in `PlayerGui` and script locals (004-neon-environment-menu)
- Luau (`--!strict`) on Roblox Studio / Roblox server and client runtimes + Roblox services and classes: `Lighting`, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect`, `PhysicsService`, `Players`, `TweenService`, `BasePart`, `Part`, `Folder`, `ScreenGui`, `CanvasGroup`, `Frame`, `TextLabel`, `TextButton`, `UIStroke`, `UICorner`, `UIGradient`, `UIScale`, `UIListLayout`, `UIPadding`, `UISizeConstraint`, `Camera`, `Humanoid`; existing `GameConfig`, `CoreSpawner`, `DepositZone`; Rojo 7.8.0 via `default.project.json` (005-arena-bounds-polish)
- No persistence. Tunables live in `ReplicatedStorage.Shared.GameConfig`; world state lives in `Lighting` and `Workspace` instances; collision groups live in the server `PhysicsService`; menu state lives per-client in `PlayerGui` and script locals (005-arena-bounds-polish)

- Luau (`--!strict`) on Roblox Studio / Roblox server runtime + Roblox engine classes and services (`ProximityPrompt`, `TweenService`, `PointLight`, `Workspace:Raycast`, `ReplicatedStorage`); `src/shared/GameConfig.luau`; Rojo 7.8.0 sync via `default.project.json` (002-fix-core-prompt-polish)

## Project Structure

```text
src/
tests/
```

## Commands

# Add commands for Luau (`--!strict`) on Roblox Studio / Roblox server runtime

## Code Style

Luau (`--!strict`) on Roblox Studio / Roblox server runtime: Follow standard conventions

## Recent Changes
- 005-arena-bounds-polish: Added Luau (`--!strict`) on Roblox Studio / Roblox server and client runtimes + Roblox services and classes: `Lighting`, `Atmosphere`, `BloomEffect`, `ColorCorrectionEffect`, `PhysicsService`, `Players`, `TweenService`, `BasePart`, `Part`, `Folder`, `ScreenGui`, `CanvasGroup`, `Frame`, `TextLabel`, `TextButton`, `UIStroke`, `UICorner`, `UIGradient`, `UIScale`, `UIListLayout`, `UIPadding`, `UISizeConstraint`, `Camera`, `Humanoid`; existing `GameConfig`, `CoreSpawner`, `DepositZone`; Rojo 7.8.0 via `default.project.json`
- 004-neon-environment-menu: Added Luau (`--!strict`) on Roblox Studio / Roblox server and client runtimes + Roblox services and classes: `Lighting`, `Atmosphere`, `BloomEffect`, `TweenService`, `Players`, `ScreenGui`, `CanvasGroup`, `TextLabel`, `TextButton`, `UIStroke`, `Camera`, `Humanoid`, `Part`; existing `GameConfig`, `CoreSpawner`, `DepositZone`; Rojo 7.8.0 via `default.project.json`
- 003-core-heist-loop: Added Luau (`--!strict`) on Roblox Studio / Roblox server runtime + Roblox engine classes and services (`ProximityPrompt`, `BasePart.Touched`, `TweenService`, `PointLight`, `Workspace:Raycast`, `ReplicatedStorage`, `Players`, `Instance`, `IntValue`); `src/shared/GameConfig.luau`; `src/server/CoreSpawner.luau`; new `src/server/DepositZone.luau`; Rojo 7.8.0 sync via `default.project.json`


<!-- MANUAL ADDITIONS START -->
<!-- MANUAL ADDITIONS END -->
