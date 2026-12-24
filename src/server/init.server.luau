--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local Remotes = require(script:WaitForChild("Remotes"))
local CoreSpawner = require(script:WaitForChild("CoreSpawner"))
local Environment = require(script:WaitForChild("Environment"))
local SecurityLasers = require(script:WaitForChild("SecurityLasers"))
local DepositZone = require(script:WaitForChild("DepositZone"))
local Upgrades = require(script:WaitForChild("Upgrades"))
local ShiftController = require(script:WaitForChild("ShiftController"))
local Monetization = require(script:WaitForChild("Monetization"))
local PlayerData = require(script:WaitForChild("PlayerData"))

-- Dependency-safe initialization order; PlayerData starts loading last so all
-- profile-ready listeners are registered before any profile resolves.
Remotes:init()
CoreSpawner:init()
Environment:init()
SecurityLasers:init()
DepositZone:init()
Upgrades:init()
ShiftController:init()
Monetization:init()
SecurityLasers:setHitHandler(function(player: Player): boolean
	return ShiftController:onLaserHit(player)
end)
PlayerData:init()

-- Player join: ensure leaderstats.Cash exists (server-authoritative economy).
Players.PlayerAdded:Connect(function(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		local folder: Instance = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder

		local cash: Instance = Instance.new("IntValue")
		cash.Name = "Cash"
		cash.Value = GameConfig.StartingCash
		cash.Parent = folder
	end

	local cashValue = leaderstats:FindFirstChild("Cash")
	if not cashValue then
		local icash: Instance = Instance.new("IntValue")
		icash.Name = "Cash"
		icash.Value = GameConfig.StartingCash
		icash.Parent = leaderstats
	end
end)

-- Server-resolved nearest core collection for touch/mobile controls.
local collectFunction = Remotes:getFunction("CollectRequest")
if collectFunction then
	collectFunction.OnServerInvoke = function(player: Player)
		local result = CoreSpawner:spawnNearestCollectible(player)
		local payload = {
			success = result.Success,
			message = result.Message,
			cashAwarded = result.CashAwarded,
		}
		local resultEvent = Remotes:getEvent("CollectResult")
		if resultEvent then
			resultEvent:FireClient(player, payload)
		end
		return payload
	end
end

-- Start the spawn loop: normal Common cores at configured interval, or rapid
-- Epic cores during an active server Epic Core Rain event.
task.spawn(function()
	while true do
		task.wait(CoreSpawner:getSpawnInterval())
		CoreSpawner:spawnNext()
	end
end)

print(
	`[NeonHeist] CoreSpawner initialized. MaxActiveCores={GameConfig.Core.Spawn.MaxActiveCores}, SpawnInterval={GameConfig.Core.Spawn.SpawnIntervalSeconds}s, Radius={GameConfig.Core.Spawn.SpawnRadiusStuds}stud`
)
