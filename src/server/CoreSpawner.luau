--!strict
type CoreRarity = "Common" | "Rare" | "Epic"
type CashReward = number

type CorePartMetadata = {
	Name: string,
	Rarity: CoreRarity,
	CashReward: CashReward,
	Color: Color3,
	IsActive: boolean,
}

type SpawnResult = {
	Part: Part?,
	Metadata: CorePartMetadata,
}

-- Simple Maid pattern for memory leak prevention
local maidTasks: { () -> () } = {}

local function giveTask(task: () -> ())
	table.insert(maidTasks, task)
end

local function doCleaning()
	for _, task: () -> () in maidTasks do
		if task then
			task()
		end
	end
	table.clear(maidTasks)
end

--[[
  CoreSpawner Module
  Manages spawning, active tracking, collection validation, and cleanup
  of glowing Core parts in a NeonHeist heist-simulator game.

  Usage:
	local CoreSpawner = require(script.Parent:WaitForChild("CoreSpawner"))
	CoreSpawner:init()
	task.spawn(function()
		while true do
			task.wait(GameConfig.Core.Spawn.SpawnIntervalSeconds)
			CoreSpawner:spawnCore("Common") -- or "Rare", "Epic"
		end
	end)
--]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

-- Load GameConfig from ReplicatedStorage.Shared (synced via Rojo default.project.json)
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DepositZone = require(script.Parent:WaitForChild("DepositZone"))

-- Module table for CoreSpawner methods
local CoreSpawner = {}

-- Private: Active core count (server-side tracking)
local activeCoreCount: number = 0

-- Internal: Find the Workspace.ActiveCores folder, creating it if missing
local function getOrCreateActiveCoresFolder(): Folder
	local activeCoresFolder = workspace:FindFirstChild("ActiveCores")
	if activeCoresFolder and activeCoresFolder:IsA("Folder") then
		return activeCoresFolder
	end

	if activeCoresFolder then
		activeCoresFolder:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "ActiveCores"
	folder.Parent = workspace
	return folder
end

--[[
  Internal: Create a Core Part with visual effects and ProximityPrompt
  - Sets up Neon Part, PointLight, TweenService animations (bobbing + rotation)
  - ProximityPrompt for server-validated collection
  - Parent to Workspace.ActiveCores
  --]]
local function createCorePart(rarity: CoreRarity, position: Vector3): Part?
	local rarityData: { [string]: any } = GameConfig.Rarities[rarity]
	if not rarityData then
		warn(`[CoreSpawner] Invalid rarity: {rarity}`)
		return nil
	end

	local core: Part = Instance.new("Part")
	core.Name = `{rarity}Core`
	core.Size = Vector3.new(1, 1, 1)
	core.Color = rarityData.Color
	core.Material = Enum.Material.Neon
	core.Anchored = true
	core.CanCollide = true
	core.Position = position
	core:SetAttribute("IsActive", true)
	core.Parent = getOrCreateActiveCoresFolder()

	-- Add PointLight for glow
	local light: PointLight = Instance.new("PointLight")
	light.Color = rarityData.Color
	light.Brightness = 0.5
	light.Range = 8
	light.Parent = core

	-- Animate bobbing and rotation with one smooth, looping, reversing tween
	-- (avoids competing CFrame updates and abrupt snap-back that made the prompt jitter)
	local activeTween: Tween = TweenService:Create(
		core,
		TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 0), -- loop forever, reverse (yoyo)
		{ CFrame = core.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(90), 0) }
	)
	activeTween:Play()
	giveTask(function()
		activeTween:Cancel()
	end)

	-- Add ProximityPrompt for server-validated collection
	local prompt: ProximityPrompt = Instance.new("ProximityPrompt")
	prompt.Name = "CoreCollectionPrompt"
	prompt.ActionText = GameConfig.Core.ProximityPrompt.ActionText
	prompt.ObjectText = string.format(GameConfig.Core.ProximityPrompt.ObjectTextFormat, rarityData.Name)
	prompt.MaxActivationDistance = GameConfig.Core.ProximityPrompt.MaxActivationDistance -- 6 studs
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.UIOffset = GameConfig.Core.ProximityPrompt.UIOffset
	prompt.Parent = core

	-- Connect the server-side collection event
	local feedbackActive: boolean = false
	local triggeredConnection = prompt.Triggered:Connect(function(player: Player)
		local result = CoreSpawner:collectCore(player, core)
		if not result.Success and result.Message == "Bag full" then
			if not feedbackActive then
				feedbackActive = true
				prompt.ActionText = "Bag Full"
				task.delay(1.5, function()
					if prompt.Parent then
						prompt.ActionText = GameConfig.Core.ProximityPrompt.ActionText
					end
					feedbackActive = false
				end)
			end
		end
	end)
	giveTask(function()
		triggeredConnection:Disconnect()
	end)

	-- Track this core in the module's active count
	activeCoreCount += 1

	-- Return the core and a cleanup binder so the spawner can track it
	return core
end

-- Internal: Check whether a planar (X/Z) spawn position respects MinSpawnSpacing
-- against every active core currently in Workspace.ActiveCores.
local function isSpawnPositionValid(x: number, z: number): boolean
	local activeCoresFolder = workspace:FindFirstChild("ActiveCores")
	if not activeCoresFolder then
		return true
	end

	for _, child in activeCoresFolder:GetChildren() do
		if child:IsA("Part") then
			local dx: number = child.Position.X - x
			local dz: number = child.Position.Z - z
			local distance: number = math.sqrt(dx * dx + dz * dz)
			if distance < GameConfig.Core.Spawn.MinSpawnSpacing then
				return false
			end
		end
	end

	return true
end

--[[
  Public: Spawn a Core at a random position within configured bounds.
  - rarity: "Common" | "Rare" | "Epic"
  - Returns the spawned Part and its metadata
--]]
function CoreSpawner:spawnCore(rarity: CoreRarity): SpawnResult
	-- Check active core limit
	if activeCoreCount >= GameConfig.Core.Spawn.MaxActiveCores then
		return { Part = nil, Metadata = { Name = "", Rarity = rarity, CashReward = 0, Color = Color3.new(), IsActive = false } }
	end

	-- Try up to SpawnPositionAttempts random candidates within spawn radius,
	-- accepting only positions at least MinSpawnSpacing from every active core.
	local chosenX: number? = nil
	local chosenZ: number? = nil
	for _ = 1, GameConfig.Core.Spawn.SpawnPositionAttempts do
		local angle: number = math.random() * math.pi * 2
		local radius: number = math.random() * GameConfig.Core.Spawn.SpawnRadiusStuds -- 50 studs
		local candidateX: number = math.cos(angle) * radius
		local candidateZ: number = math.sin(angle) * radius
		if isSpawnPositionValid(candidateX, candidateZ) then
			chosenX = candidateX
			chosenZ = candidateZ
			break
		end
	end

	if not chosenX or not chosenZ then
		-- No valid spaced position found; skip this spawn attempt until the next interval
		return { Part = nil, Metadata = { Name = "", Rarity = rarity, CashReward = 0, Color = Color3.new(), IsActive = false } }
	end

	local x: number = chosenX
	local z: number = chosenZ

	-- Find the ground Y position using a downward raycast (excluding ActiveCores so existing cores are ignored)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	local activeCoresFolder = workspace:FindFirstChild("ActiveCores")
	if activeCoresFolder then
		raycastParams.FilterDescendantsInstances = { activeCoresFolder }
	end

	local rayOrigin: Vector3 = Vector3.new(x, 100, z)
	local rayDirection: Vector3 = Vector3.new(0, -200, 0)
	local raycastResult = workspace:Raycast(rayOrigin, rayDirection, raycastParams)
	local groundY: number = if raycastResult then raycastResult.Position.Y else 0

	-- Spawn floating above the ground
	local y: number = groundY + GameConfig.Core.Spawn.MinGroundHeight
	local position: Vector3 = Vector3.new(x, y, z)

	-- Create the Core Part
	local core: Part? = createCorePart(rarity, position)
	if not core then
		return { Part = nil, Metadata = { Name = "", Rarity = rarity, CashReward = 0, Color = Color3.new(), IsActive = false } }
	end

	-- Return metadata about the spawned Core
	local metadata: CorePartMetadata = {
		Name = core.Name,
		Rarity = rarity,
		CashReward = GameConfig.Rarities[rarity].CashReward, -- 10, 35, or 100
		Color = core.Color,
		IsActive = true,
	}

	return { Part = core, Metadata = metadata }
end

--[[
  Public: Server-validated Core collection.
  - player: Player who triggered collection
  - corePart: the Part to collect
  - Returns whether collection was successful and cash awarded
--]]
function CoreSpawner:collectCore(player: Player, corePart: Part): { Success: boolean, CashAwarded: number, Message: string? }
	-- 1. Verify corePart is in Workspace.ActiveCores
	local activeCores: Folder | nil = workspace:FindFirstChild("ActiveCores")
	if not activeCores then
		return { Success = false, CashAwarded = 0, Message = "ActiveCores folder not found in Workspace" }
	end

	local isInActiveCores: boolean = table.find(activeCores:GetChildren(), corePart) ~= nil
	if not isInActiveCores then
		return { Success = false, CashAwarded = 0, Message = "Core not in ActiveCores" }
	end

	-- 2. Determine rarity from Core part name (e.g., "CommonCore" → "Common")
	if corePart:GetAttribute("IsActive") == false then
		return { Success = false, CashAwarded = 0, Message = "Core already collected" }
	end

	local rarityString: string = corePart.Name:gsub("Core$", "") -- removes "Core" suffix
	local rarity: CoreRarity = rarityString :: CoreRarity
	if not GameConfig.Rarities[rarity] then
		return { Success = false, CashAwarded = 0, Message = "Unknown Core rarity" }
	end

	local cashReward: number = GameConfig.Rarities[rarity].CashReward -- 10, 35, or 100

	-- 3. Add the core to the player's server-tracked carry bag (no Cash until deposit)
	local addResult = DepositZone:addCarriedCore(player, rarity, cashReward)
	if not addResult.Success then
		return { Success = false, CashAwarded = 0, Message = addResult.Message }
	end

	-- 4. Destroy the Core Part (this will also fire the ProximityPrompt.Triggered event,
	--    but we already handled collection above; prevent double-award by checking IsActive)
	corePart:SetAttribute("IsActive", false)
	corePart:Destroy()

	-- 5. Free spawn slot (decrement active count)
	activeCoreCount = math.max(0, activeCoreCount - 1)

	return { Success = true, CashAwarded = 0, Message = nil }
end

--[[
  Public: Clean up all tweens, connections, and reset state.
  Call this when the module is unloaded or the round restarts.
--]]
function CoreSpawner:cleanup()
	doCleaning()
	local activeCores = workspace:FindFirstChild("ActiveCores")
	if activeCores then
		for _, child in activeCores:GetChildren() do
			if child:IsA("Part") then
				child:Destroy()
			end
		end
	end
	activeCoreCount = 0
end

--[[
  Public: Initialize the module.
--]]
function CoreSpawner:init()
	getOrCreateActiveCoresFolder()
end

--[[
  Public: Get current number of active cores on the server.
--]]
function CoreSpawner:getActiveCount(): number
	return activeCoreCount
end

-- Initialize the module when required
-- Usage: local CoreSpawner = require(script.Parent.CoreSpawner)
--        CoreSpawner:init() -- no args needed; reads GameConfig from ReplicatedStorage

return CoreSpawner