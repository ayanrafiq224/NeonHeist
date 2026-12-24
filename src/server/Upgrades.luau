--!strict
-- Upgrades.luau: auto-created Neon upgrade pads near the DepositZone with
-- debounced ProximityPrompt purchases, server-authoritative Cash deduction
-- through PlayerData, persisted bag/speed levels, Extra Bag gamepass bonus,
-- and overhead BillboardGui labels.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local serverRoot = script:FindFirstAncestor("Server") :: Instance
local PlayerData = require(serverRoot:WaitForChild("PlayerData"))
local Monetization = require(serverRoot:WaitForChild("Monetization"))
local DepositZone = require(serverRoot:WaitForChild("DepositZone"))
local Remotes = require(serverRoot:WaitForChild("Remotes"))

local Upgrades = {}

local initialized: boolean = false
local lastPurchaseByPlayer: { [Player]: number } = {}

local bagLabel: TextLabel? = nil
local speedLabel: TextLabel? = nil
local displayedBagLevel: number = 0
local displayedSpeedLevel: number = 0
local labelTokens: { Bag: number, Speed: number } = { Bag = 0, Speed = 0 }

local function getOrCreateFolder(): Folder
	local config = GameConfig.Upgrades
	local existing = workspace:FindFirstChild(config.FolderName)
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local folder: Folder = Instance.new("Folder")
	folder.Name = config.FolderName
	folder.Parent = workspace
	return folder
end

local function getOrCreatePad(parent: Folder, name: string): Part
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Part") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local part: Part = Instance.new("Part")
	part.Name = name
	part.Parent = parent
	return part
end

local function getOrCreatePrompt(pad: Part): ProximityPrompt
	local existing = pad:FindFirstChild("ProximityPrompt")
	if existing and existing:IsA("ProximityPrompt") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local prompt: ProximityPrompt = Instance.new("ProximityPrompt")
	prompt.Name = "ProximityPrompt"
	prompt.Parent = pad
	return prompt
end

local function getOrCreateBillboard(pad: Part): TextLabel
	local existing = pad:FindFirstChild("UpgradeBillboard")
	if existing and existing:IsA("BillboardGui") then
		local label = existing:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			return label
		end
		existing:Destroy()
	elseif existing then
		existing:Destroy()
	end

	local config = GameConfig.Upgrades
	local billboard: BillboardGui = Instance.new("BillboardGui")
	billboard.Name = "UpgradeBillboard"
	billboard.Size = UDim2.fromOffset(config.LabelBoardSize.X, config.LabelBoardSize.Y)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, config.LabelOffsetY, 0)
	billboard.MaxDistance = config.LabelMaxDistance
	billboard.AlwaysOnTop = true
	billboard.Adornee = pad
	billboard.Parent = pad

	local label: TextLabel = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = config.LabelBackgroundColor
	label.BackgroundTransparency = config.LabelBackgroundTransparency
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = config.LabelTextColor
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = billboard

	local corner: UICorner = Instance.new("UICorner")
	corner.CornerRadius = config.LabelCornerRadius
	corner.Parent = label

	local stroke: UIStroke = Instance.new("UIStroke")
	stroke.Color = config.LabelStrokeColor
	stroke.Thickness = 1
	stroke.Transparency = config.LabelStrokeTransparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label

	return label
end

local function configurePad(
	parent: Folder,
	padName: string,
	position: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): (Part, ProximityPrompt, TextLabel)
	local pad = getOrCreatePad(parent, padName)
	pad.Anchored = true
	pad.CanCollide = true
	pad.CanTouch = false
	pad.CastShadow = false
	pad.Size = size
	pad.Position = position
	pad.Color = color
	pad.Material = material

	local prompt = getOrCreatePrompt(pad)
	local config = GameConfig.Upgrades
	prompt.ActionText = config.PromptActionText
	prompt.ObjectText = padName
	prompt.MaxActivationDistance = config.PromptMaxActivationDistance
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true

	local label = getOrCreateBillboard(pad)
	return pad, prompt, label
end

local function getMaxSpeedLevel(): number
	local speedConfig = GameConfig.Upgrades.SpeedUpgradePad
	local delta = speedConfig.MaxBaseWalkSpeed - GameConfig.Core.Carry.BaseWalkSpeed
	if delta <= 0 then
		return 0
	end
	return math.floor(delta / speedConfig.SpeedBonusPerLevel)
end

local function formatPadText(
	title: string,
	level: number,
	maxLevel: number,
	nextCost: number?
): string
	local config = GameConfig.Upgrades
	local lines: { string } = {
		title,
		string.format(config.LabelLevelFormat, level, maxLevel),
	}
	if nextCost then
		table.insert(lines, string.format(config.LabelCostFormat, nextCost))
	else
		table.insert(lines, config.LabelMaxedText)
	end
	return table.concat(lines, "\n")
end

local function updateBagLabel(level: number)
	displayedBagLevel = level
	labelTokens.Bag += 1
	local label = bagLabel
	if not label then
		return
	end
	local config = GameConfig.Upgrades
	local bagConfig = config.BagUpgradePad
	local maxLevel = #bagConfig.LevelValues
	local nextCost: number? = nil
	if level < maxLevel then
		nextCost = bagConfig.BaseCost + bagConfig.CostStep * level
	end
	label.Text = formatPadText(bagConfig.Name, level, maxLevel, nextCost)
end

local function updateSpeedLabel(level: number)
	displayedSpeedLevel = level
	labelTokens.Speed += 1
	local label = speedLabel
	if not label then
		return
	end
	local config = GameConfig.Upgrades
	local speedConfig = config.SpeedUpgradePad
	local maxLevel = getMaxSpeedLevel()
	local nextCost: number? = nil
	if level < maxLevel then
		nextCost = speedConfig.BaseCost + speedConfig.CostStep * level
	end
	label.Text = formatPadText(speedConfig.Name, level, maxLevel, nextCost)
end

local function flashLabel(kind: "Bag" | "Speed", message: string)
	local label: TextLabel? = nil
	if kind == "Bag" then
		labelTokens.Bag += 1
		label = bagLabel
	else
		labelTokens.Speed += 1
		label = speedLabel
	end
	if not label then
		return
	end
	local token = if kind == "Bag" then labelTokens.Bag else labelTokens.Speed
	local currentLabel: TextLabel = label
	currentLabel.Text = message

	task.delay(GameConfig.Upgrades.FeedbackSeconds, function()
		if currentLabel.Parent == nil then
			return
		end
		local currentToken = if kind == "Bag" then labelTokens.Bag else labelTokens.Speed
		if currentToken ~= token then
			return
		end
		if kind == "Bag" then
			updateBagLabel(displayedBagLevel)
		else
			updateSpeedLabel(displayedSpeedLevel)
		end
	end)
end

local function readBaseBagSize(level: number): number
	local carryConfig = GameConfig.Core.Carry
	if level <= 0 then
		return carryConfig.MaxBagSize
	end
	local bagConfig = GameConfig.Upgrades.BagUpgradePad
	return bagConfig.LevelValues[level] or carryConfig.MaxBagSize
end

local function applySpeedBonus(player: Player, level: number)
	local speedConfig = GameConfig.Upgrades.SpeedUpgradePad
	local carryConfig = GameConfig.Core.Carry
	local maxBonus = speedConfig.MaxBaseWalkSpeed - carryConfig.BaseWalkSpeed
	local bonus = level * speedConfig.SpeedBonusPerLevel
	if bonus > maxBonus then
		bonus = maxBonus
	end
	if bonus < 0 then
		bonus = 0
	end
	DepositZone:setSpeedBonus(player, bonus)
end

-- Public: Recompute and apply effective bag capacity for a player, including
-- the Extra Bag gamepass bonus and any saved bag upgrade level.
function Upgrades:recomputeBagCapacity(player: Player): number
	local level = PlayerData:getBagLevel(player)
	local baseSize = readBaseBagSize(level)
	local bonusSlots = Monetization:getExtraBagSlots(player)
	local effective = baseSize + bonusSlots
	DepositZone:setMaxBagSize(player, effective)
	return effective
end

local function handleBagPurchase(player: Player)
	local config = GameConfig.Upgrades
	local bagConfig = config.BagUpgradePad

	if not PlayerData:isReady(player) then
		PlayerData:waitForProfile(player, 2)
	end
	if not PlayerData:isReady(player) then
		return
	end

	local level = PlayerData:getBagLevel(player)
	local maxLevel = #bagConfig.LevelValues
	if level >= maxLevel then
		flashLabel("Bag", config.LabelMaxedText)
		return
	end

	local cost = bagConfig.BaseCost + bagConfig.CostStep * level
	if PlayerData:getCash(player) < cost then
		flashLabel("Bag", string.format(config.InsufficientCashFormat, cost))
		return
	end
	if not PlayerData:spendCash(player, cost) then
		flashLabel("Bag", string.format(config.InsufficientCashFormat, cost))
		return
	end

	local newLevel = PlayerData:setBagLevel(player, level + 1)
	Upgrades:recomputeBagCapacity(player)
	DepositZone:updateWalkSpeed(player)
	updateBagLabel(newLevel)
	local notify = Remotes:getEvent("Notify")
	if notify then
		notify:FireClient(player, { kind = "Purchase", text = "" })
	end
end

local function handleSpeedPurchase(player: Player)
	local config = GameConfig.Upgrades
	local speedConfig = config.SpeedUpgradePad

	if not PlayerData:isReady(player) then
		PlayerData:waitForProfile(player, 2)
	end
	if not PlayerData:isReady(player) then
		return
	end

	local level = PlayerData:getSpeedLevel(player)
	local maxLevel = getMaxSpeedLevel()
	if level >= maxLevel then
		flashLabel("Speed", config.LabelMaxedText)
		return
	end

	local cost = speedConfig.BaseCost + speedConfig.CostStep * level
	if PlayerData:getCash(player) < cost then
		flashLabel("Speed", string.format(config.InsufficientCashFormat, cost))
		return
	end
	if not PlayerData:spendCash(player, cost) then
		flashLabel("Speed", string.format(config.InsufficientCashFormat, cost))
		return
	end

	local newLevel = PlayerData:setSpeedLevel(player, level + 1)
	applySpeedBonus(player, newLevel)
	DepositZone:updateWalkSpeed(player)
	updateSpeedLabel(newLevel)
	local notify = Remotes:getEvent("Notify")
	if notify then
		notify:FireClient(player, { kind = "Purchase", text = "" })
	end
end

local function tryPurchase(kind: "Bag" | "Speed", player: Player)
	local config = GameConfig.Upgrades
	local now = os.clock()
	local lastPurchase = lastPurchaseByPlayer[player]
	if lastPurchase and now - lastPurchase < config.DebounceSeconds then
		return
	end
	lastPurchaseByPlayer[player] = now

	if kind == "Bag" then
		handleBagPurchase(player)
	else
		handleSpeedPurchase(player)
	end
end

local function onProfileReady(player: Player, profile: any)
	if player.Parent == nil then
		return
	end
	Upgrades:recomputeBagCapacity(player)
	local speedLevel = profile.SpeedLevel or 0
	applySpeedBonus(player, speedLevel)
	DepositZone:updateWalkSpeed(player)
	updateBagLabel(profile.BagLevel or 0)
	updateSpeedLabel(speedLevel)
end

--[[
  Public: Initialize the upgrade pads (idempotent).
  - Reuses/creates Workspace.Upgrades and both Neon pads with prompts and labels.
  - Connects debounced purchase handlers, profile-ready application, and
    gamepass ownership-changed recomputation.
--]]
function Upgrades:init()
	if initialized then
		return
	end
	initialized = true

	local config = GameConfig.Upgrades
	local bagConfig = config.BagUpgradePad
	local speedConfig = config.SpeedUpgradePad
	local folder = getOrCreateFolder()

	local _, bagPrompt, createdBagLabel = configurePad(
		folder,
		bagConfig.Name,
		bagConfig.Position,
		bagConfig.Size,
		bagConfig.Color,
		bagConfig.Material
	)
	bagLabel = createdBagLabel
	updateBagLabel(0)

	local _, speedPrompt, createdSpeedLabel = configurePad(
		folder,
		speedConfig.Name,
		speedConfig.Position,
		speedConfig.Size,
		speedConfig.Color,
		speedConfig.Material
	)
	speedLabel = createdSpeedLabel
	updateSpeedLabel(0)

	bagPrompt.Triggered:Connect(function(player: Player)
		tryPurchase("Bag", player)
	end)

	speedPrompt.Triggered:Connect(function(player: Player)
		tryPurchase("Speed", player)
	end)

	Monetization:registerOwnershipChangedCallback(function(player: Player, _passKey: string)
		if player.Parent == nil or not PlayerData:isReady(player) then
			return
		end
		Upgrades:recomputeBagCapacity(player)
		DepositZone:updateWalkSpeed(player)
	end)

	Players.PlayerAdded:Connect(function(player: Player)
		PlayerData:onProfileReady(player, onProfileReady)
	end)

	for _, player in Players:GetPlayers() do
		PlayerData:onProfileReady(player, onProfileReady)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		lastPurchaseByPlayer[player] = nil
	end)
end

return Upgrades
