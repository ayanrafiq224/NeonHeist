--!strict
-- DepositZone.luau: auto-created glowing green DepositZone pad. Owns
-- server-private per-player carry state, weight-penalized walk speed, and
-- Active-phase banking through PlayerData with streak/milestone integration.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local serverRoot = script:FindFirstAncestor("Server") :: Instance
local Remotes = require(serverRoot:WaitForChild("Remotes"))
local PlayerData = require(serverRoot:WaitForChild("PlayerData"))
local ShiftController = require(serverRoot:WaitForChild("ShiftController"))

type CoreRarity = "Common" | "Rare" | "Epic"

type CarryState = {
	Count: number,
	TotalValue: number,
	MaxBagSize: number,
	SpeedBonus: number,
}

type AddCarriedCoreResult = {
	Success: boolean,
	Message: string?,
}

type DepositResult = {
	DepositedCores: number,
	CashAwarded: number,
}

local DepositZone = {}

local carryByPlayer: { [Player]: CarryState } = {}
local hookedPlayers: { [Player]: boolean } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}
local padEnterDebounce: { [Player]: number } = {}
local initialized: boolean = false
local touchedConnection: RBXScriptConnection? = nil
local playerAddedConnection: RBXScriptConnection? = nil
local playerRemovingConnection: RBXScriptConnection? = nil

local function getOrCreateCarry(player: Player): CarryState
	local carry = carryByPlayer[player]
	if not carry then
		carry = {
			Count = 0,
			TotalValue = 0,
			MaxBagSize = GameConfig.Core.Carry.MaxBagSize,
			SpeedBonus = 0,
		}
		carryByPlayer[player] = carry
	end
	return carry
end

local function getOrCreateLeaderstats(player: Player): Instance
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		local folder: Folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder
	end
	return leaderstats
end

local function ensureBagCountValue(player: Player): IntValue
	local carry = getOrCreateCarry(player)
	local leaderstats = getOrCreateLeaderstats(player)

	local bagCount = leaderstats:FindFirstChild("BagCount")
	if bagCount and bagCount:IsA("IntValue") then
		bagCount.Value = carry.Count
		return bagCount
	end

	if bagCount then
		bagCount:Destroy()
	end

	local bagCountValue: IntValue = Instance.new("IntValue")
	bagCountValue.Name = "BagCount"
	bagCountValue.Value = carry.Count
	bagCountValue.Parent = leaderstats
	return bagCountValue
end

local function ensureMaxBagSizeValue(player: Player): IntValue
	local carry = getOrCreateCarry(player)
	local leaderstats = getOrCreateLeaderstats(player)

	local maxBagSize = leaderstats:FindFirstChild("MaxBagSize")
	if maxBagSize and maxBagSize:IsA("IntValue") then
		maxBagSize.Value = carry.MaxBagSize
		return maxBagSize
	end

	if maxBagSize then
		maxBagSize:Destroy()
	end

	local maxBagSizeValue: IntValue = Instance.new("IntValue")
	maxBagSizeValue.Name = "MaxBagSize"
	maxBagSizeValue.Value = carry.MaxBagSize
	maxBagSizeValue.Parent = leaderstats
	return maxBagSizeValue
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:IsA("Humanoid") then
		return humanoid
	end
	return nil
end

local function getOrCreateDepositPad(): Part
	local existing = workspace:FindFirstChild("DepositZone")
	if existing and existing:IsA("Part") then
		return existing
	end

	if existing then
		existing:Destroy()
	end

	local pad: Part = Instance.new("Part")
	pad.Name = "DepositZone"
	pad.Size = GameConfig.Core.DepositZone.Size
	pad.Position = GameConfig.Core.DepositZone.Position
	pad.Color = GameConfig.Core.DepositZone.Color
	pad.Material = GameConfig.Core.DepositZone.Material
	pad.Anchored = true
	pad.CanCollide = true
	pad.CastShadow = false
	pad.Parent = workspace
	return pad
end

-- Public: Return how many cores the player is currently carrying
function DepositZone:getCarriedCount(player: Player): number
	local carry = carryByPlayer[player]
	return if carry then carry.Count else 0
end

-- Public: Return the server-private total Cash value of the player's carried cores
function DepositZone:getCarriedValue(player: Player): number
	local carry = carryByPlayer[player]
	return if carry then carry.TotalValue else 0
end

-- Public: Return the player's current maximum bag capacity
function DepositZone:getMaxBagSize(player: Player): number
	return getOrCreateCarry(player).MaxBagSize
end

-- Public: Recalculate effective walk speed from base speed + upgrades - carry weight
function DepositZone:updateWalkSpeed(player: Player): number
	local carry = getOrCreateCarry(player)
	local carryConfig = GameConfig.Core.Carry
	local effectiveSpeed = carryConfig.BaseWalkSpeed
		+ carry.SpeedBonus
		- carryConfig.WeightPenaltyPerCore * carry.Count
	if effectiveSpeed < carryConfig.MinWalkSpeed then
		effectiveSpeed = carryConfig.MinWalkSpeed
	end

	local humanoid = getHumanoid(player)
	if humanoid then
		humanoid.WalkSpeed = effectiveSpeed
	end
	return effectiveSpeed
end

-- Public: Set the player's maximum bag capacity and sync leaderstats.MaxBagSize
function DepositZone:setMaxBagSize(player: Player, value: number): number
	local carry = getOrCreateCarry(player)
	if value < 1 then
		return carry.MaxBagSize
	end
	carry.MaxBagSize = value
	ensureMaxBagSizeValue(player)
	DepositZone:updateWalkSpeed(player)
	return carry.MaxBagSize
end

-- Public: Return the player's current speed upgrade bonus
function DepositZone:getSpeedBonus(player: Player): number
	return getOrCreateCarry(player).SpeedBonus
end

-- Public: Set the player's speed upgrade bonus and refresh walk speed
function DepositZone:setSpeedBonus(player: Player, bonus: number): number
	local carry = getOrCreateCarry(player)
	carry.SpeedBonus = if bonus < 0 then 0 else bonus
	DepositZone:updateWalkSpeed(player)
	return carry.SpeedBonus
end

-- Public: Clear unbanked carried cores and restore normal speed without touching Cash
function DepositZone:resetCarriedCores(player: Player): ()
	local carry = getOrCreateCarry(player)
	carry.Count = 0
	carry.TotalValue = 0
	local bagCount = ensureBagCountValue(player)
	bagCount.Value = 0
	DepositZone:updateWalkSpeed(player)
end

--[[
  Public: Add a collected core to the player's carried bag.
  - Rejects when the bag is already at the player's MaxBagSize; no state changes on rejection.
--]]
function DepositZone:addCarriedCore(player: Player, rarity: CoreRarity, cashReward: number): AddCarriedCoreResult
	if not GameConfig.Rarities[rarity] then
		return { Success = false, Message = "Unknown Core rarity" }
	end

	local carry = getOrCreateCarry(player)
	if carry.Count >= DepositZone:getMaxBagSize(player) then
		return { Success = false, Message = "Bag full" }
	end

	carry.Count += 1
	carry.TotalValue += cashReward
	local bagCount = ensureBagCountValue(player)
	bagCount.Value = carry.Count
	DepositZone:updateWalkSpeed(player)

	return { Success = true, Message = nil }
end

local function readBaseBagSize(bagLevel: number): number
	local carryConfig = GameConfig.Core.Carry
	local bagConfig = GameConfig.Upgrades.BagUpgradePad
	if bagLevel <= 0 then
		return carryConfig.MaxBagSize
	end
	return bagConfig.LevelValues[bagLevel] or carryConfig.MaxBagSize
end

local function readSpeedBonus(speedLevel: number): number
	local carryConfig = GameConfig.Core.Carry
	local speedConfig = GameConfig.Upgrades.SpeedUpgradePad
	local maxBonus = speedConfig.MaxBaseWalkSpeed - carryConfig.BaseWalkSpeed
	local bonus = speedLevel * speedConfig.SpeedBonusPerLevel
	if bonus > maxBonus then
		bonus = maxBonus
	end
	if bonus < 0 then
		bonus = 0
	end
	return bonus
end

local function getOrCreateNotifyEvent(): RemoteEvent?
	return Remotes:getEvent("Notify")
end

local function notifyDeposit(player: Player, result: DepositResult, streakMultiplier: number, milestoneEvents: { any })
	local notify = getOrCreateNotifyEvent()
	if notify then
		notify:FireClient(player, {
			kind = "Streak",
			text = string.format(GameConfig.Retention.StreakFormat, streakMultiplier),
		})
		for _, event in milestoneEvents do
			local text = string.format(GameConfig.Retention.MilestoneNotifyFormat, event.Cores, event.BonusCash)
			notify:FireClient(player, { kind = "Milestone", text = text })
		end
	end
	if result.CashAwarded > 0 and notify then
		-- Notify kind used by client audio to play the deposit SFX.
		notify:FireClient(player, { kind = "Deposit", text = "" })
	end
end

--[[
  Public: Bank all carried cores into PlayerData Cash and reset carry state.
  - Only allowed while the shift is Active.
  - Empty bag is a no-op (no streak/milestone/notification).
  - Clean deposit increments WinStreak and applies min(2.0, 1.0 + 0.25 * streak).
  - State resets synchronously so repeated Touched events cannot double-pay.
--]]
function DepositZone:depositCarriedCores(player: Player): DepositResult
	if not ShiftController:canDeposit() then
		return { DepositedCores = 0, CashAwarded = 0 }
	end

	local carry = carryByPlayer[player]
	if not carry or carry.Count <= 0 then
		return { DepositedCores = 0, CashAwarded = 0 }
	end

	if not PlayerData:isReady(player) then
		PlayerData:waitForProfile(player, 1)
	end
	if not PlayerData:isReady(player) or player.Parent == nil then
		return { DepositedCores = 0, CashAwarded = 0 }
	end

	local depositedCount: number = carry.Count
	local baseValue: number = carry.TotalValue

	-- Snapshot then reset carry synchronously to prevent double-deposit races.
	carry.Count = 0
	carry.TotalValue = 0
	local bagCount = ensureBagCountValue(player)
	bagCount.Value = 0

	local retentionConfig = GameConfig.Retention
	local newStreak = PlayerData:getWinStreak(player) + 1
	PlayerData:setWinStreak(player, newStreak)
	local multiplier = retentionConfig.BaseMultiplier + retentionConfig.StreakStep * newStreak
	if multiplier > retentionConfig.MaxMultiplier then
		multiplier = retentionConfig.MaxMultiplier
	end

	local surgeBonus = 1
	if ShiftController:isSurgeActive() then
		local configuredBonus = GameConfig.Shift.SurgeDepositBonus
		if type(configuredBonus) == "number" and configuredBonus > 0 then
			surgeBonus = configuredBonus
		end
	end
	local basePayout = math.floor(baseValue * multiplier * surgeBonus)
	local credited = PlayerData:addCash(player, basePayout, "Deposit")

	local recordResult = ShiftController:recordDeposit(player, depositedCount, baseValue, credited)
	local milestoneCash = recordResult.MilestoneCash

	DepositZone:updateWalkSpeed(player)

	local result: DepositResult = {
		DepositedCores = depositedCount,
		CashAwarded = credited + milestoneCash,
	}
	notifyDeposit(player, result, multiplier, recordResult.MilestoneEvents)
	ShiftController:sendProfileState(player)
	return result
end

-- Internal: Reset carry and apply speed once a spawned character's Humanoid is ready
local function resetForCharacter(player: Player, character: Model)
	DepositZone:resetCarriedCores(player)
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", 5)
		if not humanoid or not humanoid:IsA("Humanoid") then
			return
		end
		if player.Parent == nil or player.Character ~= character then
			return
		end
		DepositZone:updateWalkSpeed(player)
	end)
end

-- Internal: Wire per-player CharacterAdded respawn reset at most once
local function hookPlayer(player: Player)
	if hookedPlayers[player] then
		return
	end
	hookedPlayers[player] = true

	local existing = characterConnections[player]
	if existing then
		existing:Disconnect()
		characterConnections[player] = nil
	end

	characterConnections[player] = player.CharacterAdded:Connect(function(character: Model)
		resetForCharacter(player, character)
	end)

	local character = player.Character
	if character then
		resetForCharacter(player, character)
	end
end

local function onProfileReady(player: Player, profile: any)
	if player.Parent == nil then
		return
	end
	local carry = getOrCreateCarry(player)
	carry.SpeedBonus = readSpeedBonus(profile.SpeedLevel or 0)
	carry.MaxBagSize = readBaseBagSize(profile.BagLevel or 0)
	ensureBagCountValue(player)
	ensureMaxBagSizeValue(player)
	DepositZone:updateWalkSpeed(player)
end

local function initializePlayer(player: Player)
	local carry = getOrCreateCarry(player)
	carry.Count = 0
	carry.TotalValue = 0
	carry.MaxBagSize = GameConfig.Core.Carry.MaxBagSize
	carry.SpeedBonus = 0
	local bagCount = ensureBagCountValue(player)
	bagCount.Value = 0
	ensureMaxBagSizeValue(player)
	hookPlayer(player)
	PlayerData:onProfileReady(player, onProfileReady)
end

--[[
  Public: Initialize the module (idempotent).
  - Ensures BagCount/MaxBagSize defaults for existing players and new joins.
  - Resets carried cores and restores speed on respawn via CharacterAdded.
  - Applies loaded profile levels/cash on profile-ready.
  - Clears carry state/connections when a player leaves.
  - Auto-creates/reuses Workspace.DepositZone and connects its Touched handler once.
--]]
function DepositZone:init()
	if initialized then
		return
	end
	initialized = true

	for _, player: Player in Players:GetPlayers() do
		initializePlayer(player)
	end

	playerAddedConnection = Players.PlayerAdded:Connect(function(player: Player)
		initializePlayer(player)
	end)

	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player: Player)
		local connection = characterConnections[player]
		if connection then
			connection:Disconnect()
			characterConnections[player] = nil
		end
		carryByPlayer[player] = nil
		hookedPlayers[player] = nil
		padEnterDebounce[player] = nil
	end)

	local pad = getOrCreateDepositPad()
	if not touchedConnection then
		touchedConnection = pad.Touched:Connect(function(hit: BasePart)
			local character = hit:FindFirstAncestorOfClass("Model")
			if not character or not character:IsA("Model") then
				return
			end

			local player = Players:GetPlayerFromCharacter(character)
			if not player then
				return
			end

			if DepositZone:getCarriedCount(player) > 0 then
				local now = os.clock()
				local debounceSeconds = GameConfig.Shift.PadEnterDebounceSeconds
				if type(debounceSeconds) ~= "number" or debounceSeconds < 0 then
					debounceSeconds = 1.5
				end
				local last = padEnterDebounce[player]
				if not last or now - last >= debounceSeconds then
					padEnterDebounce[player] = now
					local notify = getOrCreateNotifyEvent()
					if notify then
						notify:FireClient(player, { kind = "PadEnter", text = "" })
					end
				end
			end

			DepositZone:depositCarriedCores(player)
		end)
	end
end

-- Public: Cleanup connections/state (used for teardown/unload hygiene).
function DepositZone:cleanup()
	if touchedConnection then
		touchedConnection:Disconnect()
		touchedConnection = nil
	end
	if playerAddedConnection then
		playerAddedConnection:Disconnect()
		playerAddedConnection = nil
	end
	if playerRemovingConnection then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	table.clear(carryByPlayer)
	table.clear(hookedPlayers)
	table.clear(padEnterDebounce)
end

return DepositZone
