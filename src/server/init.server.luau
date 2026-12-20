--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local CoreSpawner = require(script:WaitForChild("CoreSpawner"))
local DepositZone = require(script:WaitForChild("DepositZone"))
local Environment = require(script:WaitForChild("Environment"))
local Upgrades = require(script:WaitForChild("Upgrades"))
local SecurityLasers = require(script:WaitForChild("SecurityLasers"))

-- Initialize CoreSpawner, DepositZone, Environment, Upgrades, and SecurityLasers with config from GameConfig
CoreSpawner:init()
DepositZone:init()
Environment:init()
Upgrades:init()
SecurityLasers:init()

-- Player join: ensure leaderstats.Cash exists (constitution Principle III: server-authoritative economy)
Players.PlayerAdded:Connect(function(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		local folder: Instance = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player

		local cash: Instance = Instance.new("IntValue")
		cash.Name = "Cash"
		cash.Value = GameConfig.StartingCash -- 0 per config
		cash.Parent = folder
	end

	-- Ensure Cash IntValue exists even if already had leaderstats but missing Cash
	local cashValue = player.leaderstats:FindFirstChild("Cash")
	if not cashValue then
		local icash: Instance = Instance.new("IntValue")
		icash.Name = "Cash"
		icash.Value = GameConfig.StartingCash
		icash.Parent = player.leaderstats
	end
end)

-- Start the spawn loop: attempt to spawn a Core at the configured interval
task.spawn(function()
	while true do
		task.wait(GameConfig.Core.Spawn.SpawnIntervalSeconds) -- 3 seconds

		-- Try to spawn a Common Core (can be randomized or weighted later)
		local result = CoreSpawner:spawnCore("Common")

		if result.Part then
			-- Could log or track spawn success
			local metadata: any = result.Metadata
			-- print(`[CoreSpawner] Spawned {metadata.Rarity} Core at {metadata.Position}`)
		end
	end
end)

-- Print confirmation
print(`[NeonHeist] CoreSpawner initialized. MaxActiveCores={GameConfig.Core.Spawn.MaxActiveCores}, SpawnInterval={GameConfig.Core.Spawn.SpawnIntervalSeconds}s, Radius={GameConfig.Core.Spawn.SpawnRadiusStuds}stud`)