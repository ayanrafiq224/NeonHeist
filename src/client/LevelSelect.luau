--!strict
-- LevelSelect.luau: reusable client-only level selection panel built from
-- GameConfig.Levels and ProfileState. Shows target/duration and lock state,
-- only allows unlocked selections, sends SelectLevel to the server, refreshes
-- from ProfileState updates, and cleans up all connections on destroy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

type LevelDefinition = {
	Id: number,
	DisplayName: string,
	UnlockTarget: number,
	ShiftSeconds: number,
	LaserCount: number,
	LaserSpeedProfile: string,
	SweepSeconds: number,
	BeamPathIndexes: { number },
	ReverseAtEndpoints: boolean,
	OpposingStartOffset: number?,
}

type LevelsConfigShape = {
	MaxLevel: number,
	DefaultLevel: number,
	Definitions: { [number]: LevelDefinition },
	UnlockMessageFormat: string,
	ClearedText: string,
	LockedTextFormat: string,
	ProgressFormat: string,
	PanelTitle: string,
	CurrentText: string,
	SelectButtonText: string,
	CloseButtonText: string,
	TargetFormat: string,
	DurationFormat: string,
}

type HudStyleShape = {
	Timer: {
		WarningColor: Color3,
	},
	LevelBadge: {
		BackgroundColor: Color3,
		BackgroundTransparency: number,
		TextColor: Color3,
		ClearedColor: Color3,
		CornerRadius: UDim,
		Font: Enum.Font,
		TextSize: number,
	},
	Summary: {
		StrokeColor: Color3,
		TitleColor: Color3,
		CornerRadius: UDim,
		Padding: number,
	},
}

type RemotesShape = {
	FolderName: string,
	ProfileState: string,
	SelectLevel: string,
}

type MonetizationTextShape = {
	NoIdLabel: string,
	OfferUnavailableMessage: string,
}

export type LevelSelectController = {
	Gui: ScreenGui,
	Panel: Frame,
	SetVisible: (self: any, visible: boolean) -> (),
	Show: (self: any) -> (),
	Hide: (self: any) -> (),
	IsOpen: (self: any) -> boolean,
	Toggle: (self: any) -> (),
	SetProfileState: (self: any, payload: any) -> (),
	Refresh: (self: any) -> (),
	Destroy: (self: any) -> (),
}

type EntryWidgets = {
	LevelId: number,
	Button: TextButton,
	NameLabel: TextLabel,
	DetailsLabel: TextLabel,
	StateLabel: TextLabel,
	Stroke: UIStroke,
}

type ProfileState = {
	unlockedLevel: number,
	activeLevel: number,
}

local levels = GameConfig.Levels :: LevelsConfigShape
local hud = GameConfig.Hud :: HudStyleShape
local remotesConfig = GameConfig.Remotes :: RemotesShape
local monetizationText = GameConfig.Monetization :: MonetizationTextShape

local GUI_NAME = "LevelSelectGui"

local LevelSelect = {}
local activeController: LevelSelectController? = nil
local activeDestroyed: boolean = true

local function getPlayerGui(parentGui: PlayerGui?): PlayerGui
	if parentGui then
		return parentGui
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

function LevelSelect.new(parentGui: PlayerGui?): LevelSelectController
	if activeController and not activeDestroyed then
		activeController:Destroy()
	end

	local guiParent = getPlayerGui(parentGui)
	local existing = guiParent:FindFirstChild(GUI_NAME)
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 20
	gui.Parent = guiParent

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.85)
	panel.BackgroundColor3 = hud.LevelBadge.BackgroundColor
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Parent = backdrop

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(270, 360)
	sizeConstraint.MaxSize = Vector2.new(460, 560)
	sizeConstraint.Parent = panel

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = hud.Summary.CornerRadius
	panelCorner.Parent = panel

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = hud.Summary.StrokeColor
	panelStroke.Thickness = 2
	panelStroke.Transparency = 0.2
	panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	panelStroke.Parent = panel

	local padding = Instance.new("UIPadding")
	local pad = hud.Summary.Padding
	padding.PaddingTop = UDim.new(0, pad)
	padding.PaddingBottom = UDim.new(0, pad)
	padding.PaddingLeft = UDim.new(0, pad)
	padding.PaddingRight = UDim.new(0, pad)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.Font = hud.LevelBadge.Font
	title.Text = levels.PanelTitle
	title.TextColor3 = hud.Summary.TitleColor
	title.TextSize = hud.LevelBadge.TextSize + 4
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "LevelList"
	list.LayoutOrder = 2
	list.Size = UDim2.new(1, 0, 1, -142)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = list

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.LayoutOrder = 3
	statusLabel.Size = UDim2.new(1, 0, 0, 22)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = hud.LevelBadge.Font
	statusLabel.Text = ""
	statusLabel.TextColor3 = hud.Timer.WarningColor
	statusLabel.TextScaled = true
	statusLabel.TextXAlignment = Enum.TextXAlignment.Center
	statusLabel.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.LayoutOrder = 4
	closeButton.Size = UDim2.new(1, 0, 0, 34)
	closeButton.BackgroundColor3 = hud.LevelBadge.BackgroundColor
	closeButton.BackgroundTransparency = 0.25
	closeButton.BorderSizePixel = 0
	closeButton.AutoButtonColor = false
	closeButton.Font = hud.LevelBadge.Font
	closeButton.Text = levels.CloseButtonText
	closeButton.TextColor3 = hud.LevelBadge.TextColor
	closeButton.TextSize = hud.LevelBadge.TextSize
	closeButton.Parent = panel

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = hud.LevelBadge.CornerRadius
	closeCorner.Parent = closeButton

	local closeStroke = Instance.new("UIStroke")
	closeStroke.Color = hud.LevelBadge.TextColor
	closeStroke.Thickness = 1
	closeStroke.Transparency = 0.45
	closeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	closeStroke.Parent = closeButton

	local entries: { EntryWidgets } = {}
	local entryHeight = 64
	for levelId = 1, levels.MaxLevel do
		local def = levels.Definitions[levelId]
		if def then
			local button = Instance.new("TextButton")
			button.Name = "Level" .. tostring(levelId)
			button.LayoutOrder = levelId
			button.Size = UDim2.new(1, 0, 0, entryHeight)
			button.BackgroundColor3 = hud.LevelBadge.BackgroundColor
			button.BackgroundTransparency = hud.LevelBadge.BackgroundTransparency
			button.BorderSizePixel = 0
			button.AutoButtonColor = false
			button.Text = ""
			button.Parent = list

			local buttonCorner = Instance.new("UICorner")
			buttonCorner.CornerRadius = hud.LevelBadge.CornerRadius
			buttonCorner.Parent = button

			local buttonStroke = Instance.new("UIStroke")
			buttonStroke.Color = hud.LevelBadge.TextColor
			buttonStroke.Thickness = 1
			buttonStroke.Transparency = 0.45
			buttonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			buttonStroke.Parent = button

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Name = "Name"
			nameLabel.BackgroundTransparency = 1
			nameLabel.Position = UDim2.new(0, 10, 0, 6)
			nameLabel.Size = UDim2.new(0.55, -10, 0, 24)
			nameLabel.Font = hud.LevelBadge.Font
			nameLabel.Text = def.DisplayName
			nameLabel.TextColor3 = hud.LevelBadge.TextColor
			nameLabel.TextSize = hud.LevelBadge.TextSize
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.Parent = button

			local detailsLabel = Instance.new("TextLabel")
			detailsLabel.Name = "Details"
			detailsLabel.BackgroundTransparency = 1
			detailsLabel.Position = UDim2.new(0, 10, 0, 32)
			detailsLabel.Size = UDim2.new(0.55, -10, 0, 22)
			detailsLabel.Font = hud.LevelBadge.Font
			detailsLabel.Text = ""
			detailsLabel.TextColor3 = hud.LevelBadge.TextColor
			detailsLabel.TextSize = math.max(11, hud.LevelBadge.TextSize - 4)
			detailsLabel.TextXAlignment = Enum.TextXAlignment.Left
			detailsLabel.TextWrapped = false
			detailsLabel.Parent = button

			local stateLabel = Instance.new("TextLabel")
			stateLabel.Name = "State"
			stateLabel.BackgroundTransparency = 1
			stateLabel.Position = UDim2.new(0.55, 0, 0, 4)
			stateLabel.Size = UDim2.new(0.45, -10, 1, -8)
			stateLabel.Font = hud.LevelBadge.Font
			stateLabel.Text = ""
			stateLabel.TextColor3 = hud.LevelBadge.TextColor
			stateLabel.TextSize = math.max(11, hud.LevelBadge.TextSize - 3)
			stateLabel.TextWrapped = true
			stateLabel.TextScaled = true
			stateLabel.TextXAlignment = Enum.TextXAlignment.Right
			stateLabel.TextYAlignment = Enum.TextYAlignment.Center
			stateLabel.Parent = button

			table.insert(entries, {
				LevelId = levelId,
				Button = button,
				NameLabel = nameLabel,
				DetailsLabel = detailsLabel,
				StateLabel = stateLabel,
				Stroke = buttonStroke,
			})
		end
	end

	local destroyed = false
	local selectRemote: RemoteFunction? = nil
	local connectedFolder: Folder? = nil
	local profileEventConnected = false
	local connections: { RBXScriptConnection } = {}
	local controllerRef: LevelSelectController? = nil

	local profileState: ProfileState = {
		unlockedLevel = levels.DefaultLevel,
		activeLevel = levels.DefaultLevel,
	}

	local function setVisible(visible: boolean)
		if destroyed then
			return
		end
		gui.Enabled = visible
	end

	local function refresh()
		if destroyed then
			return
		end
		local unlocked = profileState.unlockedLevel
		local active = profileState.activeLevel
		for _, item in entries do
			local def = levels.Definitions[item.LevelId]
			if def then
				local isUnlocked = item.LevelId <= unlocked
				local isActive = item.LevelId == active
				item.NameLabel.Text = def.DisplayName
				item.NameLabel.TextColor3 = hud.LevelBadge.TextColor
				item.DetailsLabel.Text = string.format(levels.TargetFormat, def.UnlockTarget)
					.. "  |  "
					.. string.format(levels.DurationFormat, def.ShiftSeconds)
				if not isUnlocked then
					item.StateLabel.Text = string.format(levels.LockedTextFormat, def.UnlockTarget)
					item.StateLabel.TextColor3 = hud.Timer.WarningColor
				elseif isActive then
					item.StateLabel.Text = levels.CurrentText
					item.StateLabel.TextColor3 = hud.LevelBadge.ClearedColor
				else
					item.StateLabel.Text = levels.SelectButtonText
					item.StateLabel.TextColor3 = hud.LevelBadge.TextColor
				end
				item.Button.Active = isUnlocked
				item.Button.BackgroundTransparency = if isUnlocked then hud.LevelBadge.BackgroundTransparency else 0.55
				item.Button.BackgroundColor3 = if isActive
					then hud.LevelBadge.BackgroundColor:Lerp(hud.LevelBadge.ClearedColor, 0.16)
					else hud.LevelBadge.BackgroundColor
				item.Stroke.Color = if isActive then hud.LevelBadge.ClearedColor else hud.LevelBadge.TextColor
				item.Stroke.Transparency = if isUnlocked then 0.35 else 0.65
			end
		end
	end

	local function applyProfileState(payload: any)
		if destroyed or type(payload) ~= "table" then
			return
		end
		local unlocked = payload.unlockedLevel
		if type(unlocked) == "number" then
			profileState.unlockedLevel = math.clamp(math.floor(unlocked), levels.DefaultLevel, levels.MaxLevel)
		end
		local active = payload.activeLevel
		if type(active) == "number" then
			profileState.activeLevel = math.clamp(math.floor(active), levels.DefaultLevel, levels.MaxLevel)
		end
		refresh()
	end

	local function getRemoteFolder(): Folder?
		local folder = ReplicatedStorage:FindFirstChild(remotesConfig.FolderName)
		if folder and folder:IsA("Folder") then
			return folder
		end
		return nil
	end

	local function refreshRemoteRefs()
		if destroyed then
			return
		end
		local folder = getRemoteFolder()
		if not folder then
			return
		end
		if folder ~= connectedFolder then
			connectedFolder = folder
			table.insert(
				connections,
				folder.ChildAdded:Connect(function(_child: Instance)
					refreshRemoteRefs()
				end)
			)
		end
		if not selectRemote then
			local child = folder:FindFirstChild(remotesConfig.SelectLevel)
			if child and child:IsA("RemoteFunction") then
				selectRemote = child
			end
		end
		if not profileEventConnected then
			local profileRemote = folder:FindFirstChild(remotesConfig.ProfileState)
			if profileRemote and profileRemote:IsA("RemoteEvent") then
				profileEventConnected = true
				table.insert(
					connections,
					profileRemote.OnClientEvent:Connect(function(payload: any)
						if not destroyed then
							applyProfileState(payload)
						end
					end)
				)
			end
		end
	end

	local function destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		selectRemote = nil
		connectedFolder = nil
		if gui.Parent then
			gui:Destroy()
		end
		if controllerRef and activeController == controllerRef then
			activeDestroyed = true
		end
	end

	local controller: LevelSelectController = {
		Gui = gui,
		Panel = panel,
		SetVisible = function(_self: any, visible: boolean)
			setVisible(visible)
		end,
		Show = function(_self: any)
			setVisible(true)
		end,
		Hide = function(_self: any)
			setVisible(false)
		end,
		IsOpen = function(_self: any): boolean
			return (not destroyed) and gui.Enabled
		end,
		Toggle = function(_self: any)
			setVisible(not gui.Enabled)
		end,
		SetProfileState = function(_self: any, payload: any)
			applyProfileState(payload)
		end,
		Refresh = function(_self: any)
			refresh()
		end,
		Destroy = function(_self: any)
			destroy()
		end,
	}
	controllerRef = controller
	activeController = controller
	activeDestroyed = false

	table.insert(
		connections,
		closeButton.Activated:Connect(function()
			setVisible(false)
		end)
	)

	for _, item in entries do
		local levelId = item.LevelId
		table.insert(
			connections,
			item.Button.Activated:Connect(function()
				if destroyed then
					return
				end
				local def = levels.Definitions[levelId]
				if not def then
					return
				end
				if levelId > profileState.unlockedLevel then
					statusLabel.Text = string.format(levels.LockedTextFormat, def.UnlockTarget)
					return
				end
				if not selectRemote then
					refreshRemoteRefs()
				end
				local remote = selectRemote
				if not remote then
					statusLabel.Text = monetizationText.NoIdLabel
					return
				end
				statusLabel.Text = ""
				task.spawn(function()
					local ok, result = pcall(function()
						return remote:InvokeServer(levelId)
					end)
					if destroyed then
						return
					end
					if not ok then
						statusLabel.Text = monetizationText.OfferUnavailableMessage
						return
					end
					if type(result) == "table" then
						if result.allowed == true then
							setVisible(false)
							local active = result.activeLevel
							if type(active) == "number" then
								profileState.activeLevel = math.clamp(
									math.floor(active),
									levels.DefaultLevel,
									levels.MaxLevel
								)
								refresh()
							end
							local message = result.message
							statusLabel.Text = if type(message) == "string" then message else ""
						else
							local message = result.message
							statusLabel.Text = if type(message) == "string" and message ~= ""
								then message
								else monetizationText.OfferUnavailableMessage
						end
					else
						statusLabel.Text = monetizationText.OfferUnavailableMessage
					end
				end)
			end)
		)
	end

	table.insert(
		connections,
		ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
			if child.Name == remotesConfig.FolderName then
				refreshRemoteRefs()
			end
		end)
	)

	refreshRemoteRefs()
	refresh()
	return controller
end

function LevelSelect.getOrCreate(parentGui: PlayerGui?): LevelSelectController
	if activeController and not activeDestroyed then
		return activeController
	end
	return LevelSelect.new(parentGui)
end

return LevelSelect
