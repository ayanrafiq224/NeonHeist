--!strict
local GameConfig = {}

GameConfig.StartingCash = 0
GameConfig.PassiveTickSeconds = 1
GameConfig.ArenaSpawnInterval = 15

GameConfig.Rarities = {
{ Name = "Common", Color = Color3.fromRGB(180, 180, 180), CashPerSec = 2, Weight = 60 },
{ Name = "Rare", Color = Color3.fromRGB(0, 170, 255), CashPerSec = 8, Weight = 25 },
{ Name = "Epic", Color = Color3.fromRGB(170, 0, 255), CashPerSec = 25, Weight = 12 },
{ Name = "Legendary", Color = Color3.fromRGB(255, 200, 0), CashPerSec = 100, Weight = 3 },
}

GameConfig.GamePasses = {
DoubleCash = 0,
SpeedCoil = 0,
AutoCollect = 0,
}

return GameConfig
