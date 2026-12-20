--!strict
--[[
  CoreSpawner Module Contract
  Feature: 1-core-spawner — NeonHeist Glowing Core Spawner System
  Generated: 2026-12-19
  Based on: Feature spec and data-model from /sp.specify
]]

export type CoreRarity = "Common" | "Rare" | "Epic"

export type CashReward = 10 | 35 | 100

export type CorePartMetadata = {
    Name: string,
    Rarity: CoreRarity,
    CashValue: CashReward,
    Color: Color3,
    IsActive: boolean,
}

export type SpawnResult = {
    CorePart: Part,
    Metadata: CorePartMetadata,
}

export type CollectResult = {
    Success: boolean,
    CashAwarded: CashReward,
    Message: string, -- optional error message if Success == false
}

-- Module export interface
export interface CoreSpawnerInterface {
    -- Spawn a Core at a random position within configured bounds
    -- rarity: "Common" | "Rare" | "Epic"
    spawnCore(rarity: CoreRarity): SpawnResult

    -- Server-validated collection of a Core by a Player
    -- Returns whether collection was successful and cash awarded
    collectCore(player: Player, corePart: Part): CollectResult

    -- Clean up all tweens, connections, and spawned resources
    cleanup(): void

    -- Get current number of active cores on the server
    getActiveCount(): number
}

-- End of contract
-- Implementation must adhere to this interface and the --!strict typing.