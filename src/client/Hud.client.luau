--!strict
-- Hud.client.luau: compact dark-glass live HUD showing CASH: $X and BAG: X/Y.
-- Event-driven only (no per-frame loops), hidden while MainMenuGui is open,
-- persistent across respawns, and safe before leaderstats exist.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local hudConfig = GameConfig.Hud
local fallbackMaxBagSize: number = GameConfig.Core.Carry.MaxBagSize

local function getOrCreateGui(): ScreenGui
	local existing = playerGui:FindFirstChild(hudConfig.GuiName)
	if existing and existing:IsA("ScreenGui") then
		for _, child in existing:GetChildren() do
			child:Destroy()
		end
		existing.ResetOnSpawn = false
		existing.IgnoreGuiInset = false
		existing.Enabled = false
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local gui: ScreenGui = Instance.new("ScreenGui")
	gui.Name = hudConfig.GuiName
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Enabled = false
	gui.Parent = playerGui
	return gui
end

local gui = getOrCreateGui()

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = hudConfig.PanelAnchorPoint
panel.Position = hudConfig.PanelPosition
panel.Size = hudConfig.PanelSize
panel.BackgroundColor3 = hudConfig.PanelColor
panel.BackgroundTransparency = hudConfig.PanelTransparency
panel.BorderSizePixel = 0
panel.ClipsDescendants = false
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = hudConfig.PanelCornerRadius
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = hudConfig.StrokeColor
panelStroke.Thickness = hudConfig.StrokeThickness
panelStroke.Transparency = hudConfig.StrokeTransparency
panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
panelStroke.Parent = panel

local panelPadding = Instance.new("UIPadding")
panelPadding.PaddingTop = UDim.new(0, hudConfig.Padding)
panelPadding.PaddingBottom = UDim.new(0, hudConfig.Padding)
panelPadding.PaddingLeft = UDim.new(0, hudConfig.Padding)
panelPadding.PaddingRight = UDim.new(0, hudConfig.Padding)
panelPadding.Parent = panel

local panelLayout = Instance.new("UIListLayout")
panelLayout.FillDirection = Enum.FillDirection.Vertical
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
panelLayout.VerticalAlignment = Enum.VerticalAlignment.Center
panelLayout.Padding = UDim.new(0, hudConfig.Gap)
panelLayout.Parent = panel

local cashLabel = Instance.new("TextLabel")
cashLabel.Name = "CashLabel"
cashLabel.LayoutOrder = 1
cashLabel.Size = UDim2.new(1, 0, 0, hudConfig.LabelHeight)
cashLabel.BackgroundTransparency = 1
cashLabel.BorderSizePixel = 0
cashLabel.Font = hudConfig.Font
cashLabel.TextSize = hudConfig.TextSize
cashLabel.TextXAlignment = hudConfig.TextXAlignment
cashLabel.TextYAlignment = Enum.TextYAlignment.Center
cashLabel.TextColor3 = hudConfig.CashTextColor
cashLabel.Text = string.format(hudConfig.CashFormat, 0)
cashLabel.Visible = true
cashLabel.Parent = panel

local bagLabel = Instance.new("TextLabel")
bagLabel.Name = "BagLabel"
bagLabel.LayoutOrder = 2
bagLabel.Size = UDim2.new(1, 0, 0, hudConfig.LabelHeight)
bagLabel.BackgroundTransparency = 1
bagLabel.BorderSizePixel = 0
bagLabel.Font = hudConfig.Font
bagLabel.TextSize = hudConfig.TextSize
bagLabel.TextXAlignment = hudConfig.TextXAlignment
bagLabel.TextYAlignment = Enum.TextYAlignment.Center
bagLabel.TextColor3 = hudConfig.BagTextColor
bagLabel.Text = string.format(hudConfig.BagFormat, 0, fallbackMaxBagSize)
bagLabel.Visible = true
bagLabel.Parent = panel

-- [[ Live leaderstats binding ]]
local valueConnections: { RBXScriptConnection } = {}
local leaderstatsConnections: { RBXScriptConnection } = {}

local function disconnectAll(connections: { RBXScriptConnection })
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function findIntValue(parent: Instance, name: string): IntValue?
	local child = parent:FindFirstChild(name)
	if child and child:IsA("IntValue") then
		return child
	end
	return nil
end

local function isStatName(name: string): boolean
	return name == hudConfig.CashValueName
		or name == hudConfig.BagCountValueName
		or name == hudConfig.MaxBagSizeValueName
end

local function refreshValues()
	local leaderstats = player:FindFirstChild(hudConfig.LeaderstatsFolderName)
	local cashValue: number = 0
	local bagCount: number = 0
	local maxBagSize: number = fallbackMaxBagSize

	if leaderstats then
		local cash = findIntValue(leaderstats, hudConfig.CashValueName)
		if cash then
			cashValue = cash.Value
		end
		local bag = findIntValue(leaderstats, hudConfig.BagCountValueName)
		if bag then
			bagCount = bag.Value
		end
		local maxBag = findIntValue(leaderstats, hudConfig.MaxBagSizeValueName)
		if maxBag then
			maxBagSize = maxBag.Value
		end
	end
	if maxBagSize < 1 then
		maxBagSize = fallbackMaxBagSize
	end

	cashLabel.Text = string.format(hudConfig.CashFormat, math.floor(cashValue))
	bagLabel.Text = string.format(hudConfig.BagFormat, math.floor(bagCount), math.floor(maxBagSize))
	cashLabel.Visible = true
	bagLabel.Visible = true
end

local function onStatChanged()
	refreshValues()
end

local function rebindLeaderstats()
	disconnectAll(valueConnections)
	disconnectAll(leaderstatsConnections)

	local leaderstats = player:FindFirstChild(hudConfig.LeaderstatsFolderName)
	if not leaderstats then
		refreshValues()
		return
	end

	local cash = findIntValue(leaderstats, hudConfig.CashValueName)
	if cash then
		table.insert(valueConnections, cash:GetPropertyChangedSignal("Value"):Connect(onStatChanged))
	end

	local bag = findIntValue(leaderstats, hudConfig.BagCountValueName)
	if bag then
		table.insert(valueConnections, bag:GetPropertyChangedSignal("Value"):Connect(onStatChanged))
	end

	local maxBag = findIntValue(leaderstats, hudConfig.MaxBagSizeValueName)
	if maxBag then
		table.insert(valueConnections, maxBag:GetPropertyChangedSignal("Value"):Connect(onStatChanged))
	end

	table.insert(
		leaderstatsConnections,
		leaderstats.ChildAdded:Connect(function(child: Instance)
			if isStatName(child.Name) then
				rebindLeaderstats()
			end
		end)
	)
	table.insert(
		leaderstatsConnections,
		leaderstats.ChildRemoved:Connect(function(child: Instance)
			if isStatName(child.Name) then
				rebindLeaderstats()
			end
		end)
	)

	refreshValues()
end

rebindLeaderstats()

-- React to leaderstats folder (re)creation/removal and late-arriving stat values
-- (especially MaxBagSize) regardless of replication ordering.
player.ChildAdded:Connect(function(child: Instance)
	if child.Name == hudConfig.LeaderstatsFolderName then
		rebindLeaderstats()
	end
end)
player.ChildRemoved:Connect(function(child: Instance)
	if child.Name == hudConfig.LeaderstatsFolderName then
		rebindLeaderstats()
	end
end)
player.DescendantAdded:Connect(function(descendant: Instance)
	local parent = descendant.Parent
	if parent and parent.Name == hudConfig.LeaderstatsFolderName and isStatName(descendant.Name) then
		rebindLeaderstats()
	end
end)
player.DescendantRemoving:Connect(function(descendant: Instance)
	local parent = descendant.Parent
	if parent and parent.Name == hudConfig.LeaderstatsFolderName and isStatName(descendant.Name) then
		rebindLeaderstats()
	end
end)

-- [[ Menu-aware visibility ]]
local menuEnabledConnection: RBXScriptConnection? = nil
local trackedMenu: Instance? = nil

local function isMenuOpen(): boolean
	local menu = playerGui:FindFirstChild(hudConfig.MenuGuiName)
	if not menu then
		return false
	end
	if menu:IsA("ScreenGui") then
		return menu.Enabled
	end
	return true
end

local function updateVisibility()
	local shouldShow = not isMenuOpen()
	if shouldShow then
		rebindLeaderstats()
	end
	gui.Enabled = shouldShow
end

local function trackMenu()
	local menu = playerGui:FindFirstChild(hudConfig.MenuGuiName)
	if menu ~= trackedMenu then
		if menuEnabledConnection then
			menuEnabledConnection:Disconnect()
			menuEnabledConnection = nil
		end
		trackedMenu = menu
		if menu and menu:IsA("ScreenGui") then
			menuEnabledConnection = menu:GetPropertyChangedSignal("Enabled"):Connect(updateVisibility)
		end
	end
	updateVisibility()
end

playerGui.ChildAdded:Connect(function(child: Instance)
	if child.Name == hudConfig.MenuGuiName then
		trackMenu()
	end
end)
playerGui.ChildRemoved:Connect(function(child: Instance)
	if child.Name == hudConfig.MenuGuiName then
		trackMenu()
	end
end)

trackMenu()
