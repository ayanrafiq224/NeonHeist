--!strict
-- CoreSpawner.luau: manages spawning, active core tracking, collection
-- validation, cleanup, nearest-core collect requests, and server-wide Epic
-- Core Rain events. Each active core owns a tracked record so tweens,
-- connections, and instances are released on collect/destroy/cleanup.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local serverRoot = script:FindFirstAncestor("Server") :: Instance
local Remotes = require(serverRoot:WaitForChild("Remotes"))
local DepositZone = require(serverRoot:WaitForChild("DepositZone"))

type CoreRarity = "Common" | "Rare" | "Epic"

type CorePartMetadata = {
	Name: string,
	Rarity: CoreRarity,
	CashReward: number,
	Color: Color3,
	IsActive: boolean,
}

type SpawnResult = {
	Part: Part?,
	Metadata: CorePartMetadata,
}

type CollectResult = {
	Success: boolean,
	CashAwarded: number,
	Message: string?,
	CollectedCount: number?,
}

type ActiveCoreRecord = {
	part: Part,
	rarity: CoreRarity,
	prompt: ProximityPrompt,
	promptConnection: RBXScriptConnection,
	touchConnection: RBXScriptConnection?,
	touchDebounceByPlayer: { [Player]: number },
	activeTween: Tween?,
	feedbackActive: boolean,
	feedbackToken: number,
}

type RainState = {
	active: boolean,
	token: number,
	endClock: number,
	duration: number,
	intervalSeconds: number,
	maxActiveCores: number,
	rarity: CoreRarity,
}

local CoreSpawner = {}

local activeRecords: { [Part]: ActiveCoreRecord } = {}

local function notifyPlayer(player: Player, kind: string, text: string)
	local notify = Remotes:getEvent("Notify")
	if notify then
		notify:FireClient(player, { kind = kind, text = text })
	end
end
local activeCoreCount: number = 0
local rainState: RainState = {
	active = false,
	token = 0,
	endClock = 0,
	duration = 0,
	intervalSeconds = 0,
	maxActiveCores = 0,
	rarity = "Epic",
}

local function emptyMetadata(rarity: CoreRarity): CorePartMetadata
	return {
		Name = "",
		Rarity = rarity,
		CashReward = 0,
		Color = Color3.new(),
		IsActive = false,
	}
end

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

local function removeRecord(part: Part, destroyPart: boolean)
	local record = activeRecords[part]
	if not record then
		if destroyPart and part.Parent then
			part:Destroy()
		end
		return
	end
	activeRecords[part] = nil
	activeCoreCount = math.max(0, activeCoreCount - 1)

	if record.activeTween then
		record.activeTween:Cancel()
		record.activeTween = nil
	end
	if record.promptConnection then
		record.promptConnection:Disconnect()
	end
	if record.touchConnection then
		record.touchConnection:Disconnect()
		record.touchConnection = nil
	end
	table.clear(record.touchDebounceByPlayer)
	if part.Parent then
		part:SetAttribute("IsActive", false)
		if destroyPart then
			part:Destroy()
		end
	end
end

local function isSpawnPositionValid(x: number, z: number): boolean
	for part in activeRecords do
		if part.Parent then
			local dx: number = part.Position.X - x
			local dz: number = part.Position.Z - z
			local distance: number = math.sqrt(dx * dx + dz * dz)
			if distance < GameConfig.Core.Spawn.MinSpawnSpacing then
				return false
			end
		end
	end
	return true
end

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
	core.CastShadow = false
	core.Position = position
	core:SetAttribute("IsActive", true)
	core.Parent = getOrCreateActiveCoresFolder()

	-- Add PointLight for glow (client Performance module may disable on low-end).
	local light: PointLight = Instance.new("PointLight")
	light.Name = "CoreGlow"
	light.Color = rarityData.Color
	light.Brightness = 0.5
	light.Range = 8
	light.Parent = core

	local activeTween: Tween = TweenService:Create(
		core,
		TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, 0),
		{ CFrame = core.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, math.rad(90), 0) }
	)

	local prompt: ProximityPrompt = Instance.new("ProximityPrompt")
	prompt.Name = "CoreCollectionPrompt"
	prompt.ActionText = GameConfig.Core.ProximityPrompt.ActionText
	prompt.ObjectText = string.format(GameConfig.Core.ProximityPrompt.ObjectTextFormat, rarityData.Name)
	prompt.MaxActivationDistance = GameConfig.Core.ProximityPrompt.MaxActivationDistance
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.UIOffset = GameConfig.Core.ProximityPrompt.UIOffset
	prompt.Parent = core

	local record: ActiveCoreRecord = {
		part = core,
		rarity = rarity,
		prompt = prompt,
		promptConnection = nil :: any,
		touchConnection = nil,
		touchDebounceByPlayer = {},
		activeTween = activeTween,
		feedbackActive = false,
		feedbackToken = 0,
	}

	record.promptConnection = prompt.Triggered:Connect(function(player: Player)
		local result = CoreSpawner:collectCore(player, core)
		if not result.Success and result.Message == "Bag full" then
			if not record.feedbackActive and prompt.Parent then
				record.feedbackActive = true
				record.feedbackToken += 1
				local token = record.feedbackToken
				prompt.ActionText = "Bag Full"
				task.delay(1.5, function()
					if record.feedbackToken ~= token then
						return
					end
					record.feedbackActive = false
					if prompt.Parent then
						prompt.ActionText = GameConfig.Core.ProximityPrompt.ActionText
					end
				end)
			end
		end
	end)

	-- Touch auto-collect: server validates bag space and debounces per player.
	record.touchConnection = core.Touched:Connect(function(hit: BasePart)
		if core:GetAttribute("IsActive") == false then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character or not character:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		local last = record.touchDebounceByPlayer[player]
		if last and now - last < 0.25 then
			return
		end
		record.touchDebounceByPlayer[player] = now
		CoreSpawner:collectCore(player, core)
	end)

	activeRecords[core] = record
	activeCoreCount += 1
	activeTween:Play()
	return core
end

local function spawnCoreWithLimit(rarity: CoreRarity, maxActive: number): SpawnResult
	local fallback = emptyMetadata(rarity)
	if activeCoreCount >= maxActive then
		return { Part = nil, Metadata = fallback }
	end

	local spawnConfig = GameConfig.Core.Spawn
	local chosenX: number? = nil
	local chosenZ: number? = nil
	for _ = 1, spawnConfig.SpawnPositionAttempts do
		local angle: number = math.random() * math.pi * 2
		local radius: number = math.random() * spawnConfig.SpawnRadiusStuds
		local candidateX: number = math.cos(angle) * radius
		local candidateZ: number = math.sin(angle) * radius
		if isSpawnPositionValid(candidateX, candidateZ) then
			chosenX = candidateX
			chosenZ = candidateZ
			break
		end
	end

	if not chosenX or not chosenZ then
		return { Part = nil, Metadata = fallback }
	end

	local x: number = chosenX
	local z: number = chosenZ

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
	local y: number = groundY + spawnConfig.MinGroundHeight
	local position: Vector3 = Vector3.new(x, y, z)

	local core: Part? = createCorePart(rarity, position)
	if not core then
		return { Part = nil, Metadata = fallback }
	end

	local rarityData = GameConfig.Rarities[rarity]
	local metadata: CorePartMetadata = {
		Name = core.Name,
		Rarity = rarity,
		CashReward = rarityData.CashReward,
		Color = core.Color,
		IsActive = true,
	}
	return { Part = core, Metadata = metadata }
end

--[[
  Public: Spawn a Core at a random position within configured bounds.
  - rarity: "Common" | "Rare" | "Epic"
  - Returns the spawned Part and its metadata
--]]
function CoreSpawner:spawnCore(rarity: CoreRarity): SpawnResult
	return spawnCoreWithLimit(rarity, GameConfig.Core.Spawn.MaxActiveCores)
end

--[[
  Public: Spawn the next core for the active spawn mode (rain Epic or normal Common).
--]]
function CoreSpawner:spawnNext(): SpawnResult
	if rainState.active then
		return spawnCoreWithLimit(rainState.rarity, rainState.maxActiveCores)
	end
	return spawnCoreWithLimit("Common", GameConfig.Core.Spawn.MaxActiveCores)
end

--[[
  Public: Return the delay between spawn attempts for the current mode.
--]]
function CoreSpawner:getSpawnInterval(): number
	if rainState.active then
		return rainState.intervalSeconds
	end
	return GameConfig.Core.Spawn.SpawnIntervalSeconds
end

--[[
  Public: Server-validated Core collection.
--]]
function CoreSpawner:collectCore(player: Player, corePart: Part): CollectResult
	local activeCores: Folder | nil = workspace:FindFirstChild("ActiveCores")
	if not activeCores then
		return { Success = false, CashAwarded = 0, Message = "ActiveCores folder not found in Workspace" }
	end

	local record = activeRecords[corePart]
	if not record or corePart.Parent ~= activeCores then
		return { Success = false, CashAwarded = 0, Message = "Core not in ActiveCores" }
	end

	if corePart:GetAttribute("IsActive") == false then
		return { Success = false, CashAwarded = 0, Message = "Core already collected" }
	end

	local rarity: CoreRarity = record.rarity
	if not GameConfig.Rarities[rarity] then
		return { Success = false, CashAwarded = 0, Message = "Unknown Core rarity" }
	end

	local cashReward: number = GameConfig.Rarities[rarity].CashReward

	local addResult = DepositZone:addCarriedCore(player, rarity, cashReward)
	if not addResult.Success then
		return { Success = false, CashAwarded = 0, Message = addResult.Message }
	end

	removeRecord(corePart, true)
	notifyPlayer(player, "Collect", "")
	return { Success = true, CashAwarded = 0, Message = nil, CollectedCount = 1 }
end

--[[
  Public: Resolve and collect the nearest active core within prompt distance
  plus a small server tolerance. Used by mobile/touch collect requests.
--]]
function CoreSpawner:spawnNearestCollectible(player: Player): CollectResult
	local character = player.Character
	if not character then
		return { Success = false, CashAwarded = 0, Message = "No core in range" }
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		root = character:FindFirstChild("Head")
	end
	if not root or not root:IsA("BasePart") then
		return { Success = false, CashAwarded = 0, Message = "No core in range" }
	end

	local maxDistance = GameConfig.Core.ProximityPrompt.MaxActivationDistance + 2
	local origin = (root :: BasePart).Position
	local nearestPart: Part? = nil
	local nearestDistance = maxDistance

	for part in activeRecords do
		if part.Parent and part:GetAttribute("IsActive") ~= false then
			local distance = (part.Position - origin).Magnitude
			if distance <= nearestDistance then
				nearestDistance = distance
				nearestPart = part
			end
		end
	end

	if not nearestPart then
		return { Success = false, CashAwarded = 0, Message = "No core in range" }
	end

	return CoreSpawner:collectCore(player, nearestPart)
end

-- Public: Whether the server Epic Core Rain event is currently active.
function CoreSpawner:isRainActive(): boolean
	return rainState.active
end

-- Public: Remaining seconds of the active Epic Core Rain event.
function CoreSpawner:getRainRemaining(): number
	if not rainState.active then
		return 0
	end
	return math.max(0, rainState.endClock - os.clock())
end

--[[
  Public: Start (or restart) the server-wide Epic Core Rain event for the
  configured product duration. Single token/timer, no stacking.
--]]
function CoreSpawner:startEpicRain(productConfig: any): boolean
	if type(productConfig) ~= "table" then
		return false
	end
	local duration = productConfig.DurationSeconds
	if type(duration) ~= "number" or duration <= 0 then
		duration = 30
	end
	local interval = productConfig.SpawnIntervalSeconds
	if type(interval) ~= "number" or interval <= 0 then
		interval = 1
	end
	local maxCores = productConfig.MaxActiveCores
	if type(maxCores) ~= "number" or maxCores < 1 then
		maxCores = 12
	end
	local rarity: CoreRarity = "Epic"
	if productConfig.Rarity == "Common" or productConfig.Rarity == "Rare" or productConfig.Rarity == "Epic" then
		rarity = productConfig.Rarity
	end

	rainState.token += 1
	local token = rainState.token
	local now = os.clock()
	rainState.active = true
	rainState.endClock = now + duration
	rainState.duration = duration
	rainState.intervalSeconds = interval
	rainState.maxActiveCores = math.floor(maxCores)
	rainState.rarity = rarity

	-- Spawn an immediate first core so the event is visible right away.
	spawnCoreWithLimit(rarity, rainState.maxActiveCores)

	task.delay(duration, function()
		if rainState.token ~= token then
			return
		end
		rainState.active = false
		rainState.endClock = 0
	end)
	return true
end

--[[
  Public: Clean up all active records, tweens, connections, and rain state.
--]]
function CoreSpawner:cleanup()
	rainState.token += 1
	rainState.active = false
	rainState.endClock = 0

	local snapshot: { ActiveCoreRecord } = {}
	for _, record in activeRecords do
		table.insert(snapshot, record)
	end
	for _, record in snapshot do
		record.feedbackToken += 1
		removeRecord(record.part, true)
	end
	table.clear(activeRecords)
	activeCoreCount = 0

	local activeCores = workspace:FindFirstChild("ActiveCores")
	if activeCores then
		for _, child in activeCores:GetChildren() do
			if child:IsA("Part") then
				child:Destroy()
			end
		end
	end
end

-- Public: Initialize the module.
function CoreSpawner:init()
	getOrCreateActiveCoresFolder()
end

-- Public: Get current number of active cores on the server.
function CoreSpawner:getActiveCount(): number
	return activeCoreCount
end

-- Keep Players reference alive for future diagnostics hooks.
local _players = Players

return CoreSpawner
