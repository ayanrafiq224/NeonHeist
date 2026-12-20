--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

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

--[[
  DepositZone Module
  Manages the auto-created glowing green DepositZone pad in Workspace,
  server-private per-player carry state (count, value, max bag size, speed bonus),
  BagCount / MaxBagSize leaderstat mirroring, weight-penalized walk speed,
  and banking carried cores into leaderstats.Cash when a player touches the pad.
--]]

local DepositZone = {}

-- Server-private carry state per player (never exposed to clients)
local carryByPlayer: { [Player]: CarryState } = {}
local hookedPlayers = setmetatable({}, { __mode = "k" }) :: { [Player]: boolean }
local initialized: boolean = false
local touchedConnection: RBXScriptConnection? = nil

-- Internal: Lazily create and return a player's carry state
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

-- Internal: Ensure leaderstats exists for the player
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

-- Internal: Find or create the BagCount IntValue under leaderstats and sync it to carried count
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

-- Internal: Find or create the MaxBagSize IntValue under leaderstats and sync it to state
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

-- Internal: Find or create the Cash IntValue under leaderstats
local function ensureCashValue(player: Player): IntValue
	local leaderstats = getOrCreateLeaderstats(player)

	local cash = leaderstats:FindFirstChild("Cash")
	if cash and cash:IsA("IntValue") then
		return cash
	end

	if cash then
		cash:Destroy()
	end

	local cashValue: IntValue = Instance.new("IntValue")
	cashValue.Name = "Cash"
	cashValue.Value = GameConfig.StartingCash -- 0 per config
	cashValue.Parent = leaderstats
	return cashValue
end

-- Internal: Return the player's current Humanoid when available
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

-- Internal: Find and reuse Workspace.DepositZone if it is a Part, otherwise create it from config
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

--[[
  Public: Bank all carried cores into leaderstats.Cash and reset carry state.
  - Empty bag is a no-op.
  - State resets synchronously so repeated Touched events cannot double-pay.
--]]
function DepositZone:depositCarriedCores(player: Player): DepositResult
	local carry = carryByPlayer[player]
	if not carry or carry.Count <= 0 then
		return { DepositedCores = 0, CashAwarded = 0 }
	end

	local depositedCount: number = carry.Count
	local awarded: number = carry.TotalValue

	local cash = ensureCashValue(player)
	cash.Value += awarded

	DepositZone:resetCarriedCores(player)

	return { DepositedCores = depositedCount, CashAwarded = awarded }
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

	player.CharacterAdded:Connect(function(character: Model)
		resetForCharacter(player, character)
	end)

	local character = player.Character
	if character then
		resetForCharacter(player, character)
	end
end

--[[
  Public: Initialize the module (idempotent).
  - Ensures BagCount/MaxBagSize defaults for existing players and new joins.
  - Resets carried cores and restores speed on respawn via CharacterAdded.
  - Clears carry state when a player leaves.
  - Auto-creates/reuses Workspace.DepositZone and connects its Touched handler once.
--]]
function DepositZone:init()
	if initialized then
		return
	end
	initialized = true

	for _, player: Player in Players:GetPlayers() do
		local carry = getOrCreateCarry(player)
		carry.Count = 0
		carry.TotalValue = 0
		carry.MaxBagSize = GameConfig.Core.Carry.MaxBagSize
		carry.SpeedBonus = 0
		local bagCount = ensureBagCountValue(player)
		bagCount.Value = 0
		ensureMaxBagSizeValue(player)
		hookPlayer(player)
	end

	Players.PlayerAdded:Connect(function(player: Player)
		local carry = getOrCreateCarry(player)
		carry.Count = 0
		carry.TotalValue = 0
		carry.MaxBagSize = GameConfig.Core.Carry.MaxBagSize
		carry.SpeedBonus = 0
		local bagCount = ensureBagCountValue(player)
		bagCount.Value = 0
		ensureMaxBagSizeValue(player)
		hookPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		carryByPlayer[player] = nil
		hookedPlayers[player] = nil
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

			DepositZone:depositCarriedCores(player)
		end)
	end
end

return DepositZone
