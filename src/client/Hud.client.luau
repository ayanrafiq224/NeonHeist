--!strict
-- Hud.client.luau: compact dark-glass live HUD showing CASH/BAG, shift timer,
-- level badge/progress, Laser Surge indicator, streak, summary card, mute
-- toggle, +15s Extra Time offer, and shared level selection. Event-driven only
-- (no per-frame loops), persistent across respawns, and safe before leaderstats.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local LevelSelect = require(script.Parent:WaitForChild("LevelSelect"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local hudConfig = GameConfig.Hud
local shiftConfig = GameConfig.Shift
local levelsConfig = GameConfig.Levels
local retentionConfig = GameConfig.Retention
local monetizationConfig = GameConfig.Monetization
local remotesConfig = GameConfig.Remotes
local fallbackMaxBagSize: number = GameConfig.Core.Carry.MaxBagSize

Audio:init()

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
local levelSelect = LevelSelect.getOrCreate(playerGui)

--[[ Existing cash / bag panel ]]
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = hudConfig.PanelAnchorPoint
panel.Position = hudConfig.PanelPosition
panel.Size = hudConfig.PanelSize
panel.BackgroundColor3 = hudConfig.PanelColor
panel.BackgroundTransparency = hudConfig.PanelTransparency
panel.BorderSizePixel = 0
panel.ClipsDescendants = false
panel.Active = false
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

--[[ Timer / surge / level badge ]] 
local surgeLabel = Instance.new("TextLabel")
surgeLabel.Name = "SurgeIndicator"
surgeLabel.AnchorPoint = hudConfig.Surge.AnchorPoint
surgeLabel.Position = hudConfig.Surge.Position
surgeLabel.Size = hudConfig.Surge.Size
surgeLabel.BackgroundColor3 = hudConfig.Surge.BackgroundColor
surgeLabel.BackgroundTransparency = hudConfig.Surge.BackgroundTransparency
surgeLabel.BorderSizePixel = 0
surgeLabel.Font = hudConfig.Surge.Font
surgeLabel.Text = shiftConfig.SurgeIndicatorText
surgeLabel.TextColor3 = hudConfig.Surge.Color
surgeLabel.TextSize = hudConfig.Surge.TextSize
surgeLabel.TextScaled = true
surgeLabel.Visible = false
surgeLabel.Active = false
surgeLabel.Parent = gui

local surgeCorner = Instance.new("UICorner")
surgeCorner.CornerRadius = hudConfig.LevelBadge.CornerRadius
surgeCorner.Parent = surgeLabel

local surgeStroke = Instance.new("UIStroke")
surgeStroke.Color = hudConfig.Surge.Color
surgeStroke.Thickness = 1
surgeStroke.Transparency = 0.25
surgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
surgeStroke.Parent = surgeLabel

local timerPanel = Instance.new("Frame")
timerPanel.Name = "TimerPanel"
timerPanel.AnchorPoint = hudConfig.Timer.AnchorPoint
timerPanel.Position = hudConfig.Timer.Position
timerPanel.Size = hudConfig.Timer.Size
timerPanel.BackgroundColor3 = hudConfig.Timer.BackgroundColor
timerPanel.BackgroundTransparency = hudConfig.Timer.BackgroundTransparency
timerPanel.BorderSizePixel = 0
timerPanel.Active = false
timerPanel.Parent = gui

local timerCorner = Instance.new("UICorner")
timerCorner.CornerRadius = hudConfig.Timer.CornerRadius
timerCorner.Parent = timerPanel

local timerLabel = Instance.new("TextLabel")
timerLabel.Name = "Timer"
timerLabel.Size = UDim2.fromScale(1, 1)
timerLabel.BackgroundTransparency = 1
timerLabel.BorderSizePixel = 0
timerLabel.Font = hudConfig.Timer.Font
timerLabel.Text = string.format(shiftConfig.TimerFormat, 0, 0)
timerLabel.TextColor3 = hudConfig.Timer.TextColor
timerLabel.TextSize = hudConfig.Timer.TextSize
timerLabel.TextXAlignment = Enum.TextXAlignment.Center
timerLabel.TextYAlignment = Enum.TextYAlignment.Center
timerLabel.Active = false
timerLabel.Parent = timerPanel

local levelBadge = Instance.new("TextButton")
levelBadge.Name = "LevelBadge"
levelBadge.AnchorPoint = Vector2.new(0.5, 0)
levelBadge.Position = hudConfig.LevelBadge.Position
levelBadge.Size = hudConfig.LevelBadge.Size
levelBadge.BackgroundColor3 = hudConfig.LevelBadge.BackgroundColor
levelBadge.BackgroundTransparency = hudConfig.LevelBadge.BackgroundTransparency
levelBadge.BorderSizePixel = 0
levelBadge.AutoButtonColor = false
levelBadge.Font = hudConfig.LevelBadge.Font
levelBadge.Text = string.format(hudConfig.LevelBadge.TextFormat, levelsConfig.DefaultLevel)
levelBadge.TextColor3 = hudConfig.LevelBadge.TextColor
levelBadge.TextSize = hudConfig.LevelBadge.TextSize
levelBadge.TextScaled = true
levelBadge.TextXAlignment = Enum.TextXAlignment.Center
levelBadge.TextYAlignment = Enum.TextYAlignment.Center
levelBadge.Parent = gui

local levelBadgeCorner = Instance.new("UICorner")
levelBadgeCorner.CornerRadius = hudConfig.LevelBadge.CornerRadius
levelBadgeCorner.Parent = levelBadge

local levelBadgeStroke = Instance.new("UIStroke")
levelBadgeStroke.Color = hudConfig.StrokeColor
levelBadgeStroke.Thickness = 1
levelBadgeStroke.Transparency = 0.45
levelBadgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
levelBadgeStroke.Parent = levelBadge

local streakLabel = Instance.new("TextLabel")
streakLabel.Name = "StreakLabel"
streakLabel.AnchorPoint = hudConfig.Streak.AnchorPoint
streakLabel.Position = hudConfig.Streak.Position
streakLabel.Size = hudConfig.Streak.Size
streakLabel.BackgroundColor3 = hudConfig.Streak.BackgroundColor
streakLabel.BackgroundTransparency = hudConfig.Streak.BackgroundTransparency
streakLabel.BorderSizePixel = 0
streakLabel.Font = hudConfig.Streak.Font
streakLabel.Text = string.format(hudConfig.Streak.Format, retentionConfig.BaseMultiplier)
streakLabel.TextColor3 = hudConfig.Streak.TextColor
streakLabel.TextSize = hudConfig.Streak.TextSize
streakLabel.TextScaled = true
streakLabel.Active = false
streakLabel.Parent = gui

local streakCorner = Instance.new("UICorner")
streakCorner.CornerRadius = hudConfig.Streak.CornerRadius
streakCorner.Parent = streakLabel

local streakStroke = Instance.new("UIStroke")
streakStroke.Color = hudConfig.Streak.TextColor
streakStroke.Thickness = 1
streakStroke.Transparency = 0.55
streakStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
streakStroke.Parent = streakLabel

--[[ Mute toggle and +15s offer ]]
local muteButton = Instance.new("TextButton")
muteButton.Name = "MuteButton"
muteButton.AnchorPoint = hudConfig.Mute.AnchorPoint
muteButton.Position = hudConfig.Mute.Position
muteButton.Size = hudConfig.Mute.Size
muteButton.BackgroundColor3 = hudConfig.Mute.BackgroundColor
muteButton.BackgroundTransparency = hudConfig.Mute.BackgroundTransparency
muteButton.BorderSizePixel = 0
muteButton.AutoButtonColor = false
muteButton.Font = hudConfig.Mute.Font
muteButton.Text = hudConfig.Mute.OnText
muteButton.TextColor3 = hudConfig.Mute.TextColor
muteButton.TextSize = hudConfig.Mute.TextSize
muteButton.TextScaled = true
muteButton.Parent = gui

local muteCorner = Instance.new("UICorner")
muteCorner.CornerRadius = hudConfig.Mute.CornerRadius
muteCorner.Parent = muteButton

local muteStroke = Instance.new("UIStroke")
muteStroke.Color = hudConfig.Mute.StrokeColor
muteStroke.Thickness = 1
muteStroke.Transparency = hudConfig.Mute.StrokeTransparency
muteStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
muteStroke.Parent = muteButton

local extraTimeButton = Instance.new("TextButton")
extraTimeButton.Name = "ExtraTimeOffer"
extraTimeButton.AnchorPoint = hudConfig.ExtraTimeOffer.AnchorPoint
extraTimeButton.Position = hudConfig.ExtraTimeOffer.Position
extraTimeButton.Size = hudConfig.ExtraTimeOffer.Size
extraTimeButton.BackgroundColor3 = hudConfig.ExtraTimeOffer.BackgroundColor
extraTimeButton.BackgroundTransparency = hudConfig.ExtraTimeOffer.BackgroundTransparency
extraTimeButton.BorderSizePixel = 0
extraTimeButton.AutoButtonColor = false
extraTimeButton.Font = hudConfig.ExtraTimeOffer.Font
extraTimeButton.Text = hudConfig.ExtraTimeOffer.Text
extraTimeButton.TextColor3 = hudConfig.ExtraTimeOffer.TextColor
extraTimeButton.TextSize = hudConfig.ExtraTimeOffer.TextSize
extraTimeButton.TextScaled = true
extraTimeButton.Visible = false
extraTimeButton.Active = false
extraTimeButton.Parent = gui

local extraTimeCorner = Instance.new("UICorner")
extraTimeCorner.CornerRadius = hudConfig.ExtraTimeOffer.CornerRadius
extraTimeCorner.Parent = extraTimeButton

local extraTimeStroke = Instance.new("UIStroke")
extraTimeStroke.Color = hudConfig.ExtraTimeOffer.StrokeColor
extraTimeStroke.Thickness = 1
extraTimeStroke.Transparency = 0.25
extraTimeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
extraTimeStroke.Parent = extraTimeButton

--[[ Non-blocking notification label ]]
local notificationLabel = Instance.new("TextLabel")
notificationLabel.Name = "Notification"
notificationLabel.AnchorPoint = Vector2.new(0.5, 0)
notificationLabel.Position = UDim2.new(0.5, 0, 0, 176)
notificationLabel.Size = UDim2.new(0, 280, 0, 26)
notificationLabel.BackgroundColor3 = hudConfig.PanelColor
notificationLabel.BackgroundTransparency = 0.3
notificationLabel.BorderSizePixel = 0
notificationLabel.Font = hudConfig.Font
notificationLabel.Text = ""
notificationLabel.TextColor3 = hudConfig.LevelBadge.TextColor
notificationLabel.TextSize = 12
notificationLabel.TextScaled = true
notificationLabel.TextWrapped = true
notificationLabel.Visible = false
notificationLabel.Active = false
notificationLabel.Parent = gui

local notificationCorner = Instance.new("UICorner")
notificationCorner.CornerRadius = hudConfig.LevelBadge.CornerRadius
notificationCorner.Parent = notificationLabel

local notificationStroke = Instance.new("UIStroke")
notificationStroke.Color = hudConfig.StrokeColor
notificationStroke.Thickness = 1
notificationStroke.Transparency = 0.4
notificationStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
notificationStroke.Parent = notificationLabel

--[[ Red hit/surge vignette overlay (ZIndex 0 so it stays behind HUD) ]]
local feedbackConfig = hudConfig.Feedback
local vignette = Instance.new("Frame")
vignette.Name = "FeedbackVignette"
vignette.AnchorPoint = Vector2.new(0, 0)
vignette.Position = UDim2.fromScale(0, 0)
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundColor3 = feedbackConfig.VignetteColor
vignette.BackgroundTransparency = 1
vignette.BorderSizePixel = 0
vignette.Active = false
vignette.Visible = false
vignette.ZIndex = 0
vignette.Parent = gui

local vignetteStroke = Instance.new("UIStroke")
vignetteStroke.Color = feedbackConfig.VignetteColor
vignetteStroke.Thickness = feedbackConfig.VignetteThickness
vignetteStroke.Transparency = 1
vignetteStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
vignetteStroke.Parent = vignette

--[[ Non-blocking summary card ]]
local summaryCard = Instance.new("Frame")
summaryCard.Name = "SummaryCard"
summaryCard.AnchorPoint = hudConfig.Summary.AnchorPoint
summaryCard.Position = hudConfig.Summary.Position
summaryCard.Size = hudConfig.Summary.Size
summaryCard.BackgroundColor3 = hudConfig.Summary.BackgroundColor
summaryCard.BackgroundTransparency = hudConfig.Summary.BackgroundTransparency
summaryCard.BorderSizePixel = 0
summaryCard.Active = false
summaryCard.Visible = false
summaryCard.Parent = gui

local summaryCorner = Instance.new("UICorner")
summaryCorner.CornerRadius = hudConfig.Summary.CornerRadius
summaryCorner.Parent = summaryCard

local summaryStroke = Instance.new("UIStroke")
summaryStroke.Color = hudConfig.Summary.StrokeColor
summaryStroke.Thickness = 2
summaryStroke.Transparency = 0.2
summaryStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
summaryStroke.Parent = summaryCard

local summaryPadding = Instance.new("UIPadding")
summaryPadding.PaddingTop = UDim.new(0, hudConfig.Summary.Padding)
summaryPadding.PaddingBottom = UDim.new(0, hudConfig.Summary.Padding)
summaryPadding.PaddingLeft = UDim.new(0, hudConfig.Summary.Padding)
summaryPadding.PaddingRight = UDim.new(0, hudConfig.Summary.Padding)
summaryPadding.Parent = summaryCard

local summaryLayout = Instance.new("UIListLayout")
summaryLayout.FillDirection = Enum.FillDirection.Vertical
summaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
summaryLayout.Padding = UDim.new(0, hudConfig.Summary.Gap)
summaryLayout.Parent = summaryCard

local summaryScale = Instance.new("UIScale")
summaryScale.Scale = 1
summaryScale.Parent = summaryCard

local function createSummaryLabel(name: string, order: number, height: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, height)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = hudConfig.Summary.Font
	label.Text = ""
	label.TextColor3 = if color then color else hudConfig.Summary.TextColor
	label.TextSize = hudConfig.Summary.TextSize
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Active = false
	label.Parent = summaryCard
	return label
end

local summaryTitle = createSummaryLabel("Title", 1, 30, hudConfig.Summary.TitleColor)
summaryTitle.Text = hudConfig.Summary.TitleText
local summaryClear = createSummaryLabel("Cleared", 2, 24, hudConfig.LevelBadge.ClearedColor)
summaryClear.Visible = false
local summaryCash = createSummaryLabel("CashEarned", 3, 26)
local summaryCores = createSummaryLabel("CoresDeposited", 4, 26)
local summaryProgress = createSummaryLabel("LevelProgress", 5, 26)
local summaryBest = createSummaryLabel("BestScore", 6, 26)
local summaryBonus = createSummaryLabel("BonusStreak", 7, 24, hudConfig.Streak.TextColor)
summaryBonus.Visible = false
local summarySoClose = createSummaryLabel("SoClose", 8, 24, hudConfig.Summary.SoCloseColor)
summarySoClose.Visible = false

local summaryButtonRow = Instance.new("Frame")
summaryButtonRow.Name = "ButtonRow"
summaryButtonRow.LayoutOrder = 9
summaryButtonRow.Size = UDim2.new(0.92, 0, 0, 40)
summaryButtonRow.BackgroundTransparency = 1
summaryButtonRow.BorderSizePixel = 0
summaryButtonRow.Parent = summaryCard

local summaryButtonLayout = Instance.new("UIListLayout")
summaryButtonLayout.FillDirection = Enum.FillDirection.Horizontal
summaryButtonLayout.SortOrder = Enum.SortOrder.LayoutOrder
summaryButtonLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
summaryButtonLayout.VerticalAlignment = Enum.VerticalAlignment.Center
summaryButtonLayout.Padding = UDim.new(0, 10)
summaryButtonLayout.Parent = summaryButtonRow

local function createSummaryButton(name: string, order: number, text: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.LayoutOrder = order
	button.Size = UDim2.new(0.48, 0, 1, 0)
	button.BackgroundColor3 = hudConfig.Summary.TitleColor
	button.BackgroundTransparency = 0.15
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = hudConfig.Summary.Font
	button.Text = text
	button.TextColor3 = hudConfig.Summary.BackgroundColor
	button.TextSize = 18
	button.TextScaled = true
	button.Active = false
	button.Parent = summaryButtonRow

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.Color = hudConfig.Summary.StrokeColor
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	return button
end

local playAgainButton = createSummaryButton("PlayAgain", 1, hudConfig.Summary.PlayAgainText)
local menuButton = createSummaryButton("MenuButton", 2, hudConfig.Summary.MenuText)
menuButton.BackgroundColor3 = hudConfig.Mute.BackgroundColor
menuButton.TextColor3 = hudConfig.Summary.TextColor
menuButton.Visible = false

--[[ State and helpers ]]
local destroyed = false
local connections: { RBXScriptConnection } = {}
local valueConnections: { RBXScriptConnection } = {}
local leaderstatsConnections: { RBXScriptConnection } = {}
local boundEventNames: { [string]: boolean } = {}
local connectedFolder: Folder? = nil
local menuEnabledConnection: RBXScriptConnection? = nil
local trackedMenu: Instance? = nil

local phase: string = shiftConfig.LobbyPhase
local remainingSeconds: number = 0
local surgeActive = false
local activeLevel: number = levelsConfig.DefaultLevel
local levelProgress: number = 0
local levelCleared = false
local unlockedLevel: number = levelsConfig.DefaultLevel
local winStreak: number = 0
local bestScores: { [number]: number } = {}
local currentRoundId: number = 0
local lastWinSfxAt: number = -math.huge
local winSfxKey: string? = nil
local summaryCleared = false
local summaryToken = 0
local notificationToken = 0
local notificationTween: Tween? = nil
local summaryTween: Tween? = nil
local extraTimeInFlight = false
local feedbackToken = 0
local feedbackTweens: { Tween } = {}
local shakeTween: Tween? = nil

--[[ Hit/surge feedback helpers ]]
local function cancelFeedbackTweens()
	for _, tween in feedbackTweens do
		tween:Cancel()
	end
	table.clear(feedbackTweens)
end

local function flashVignette()
	if destroyed then
		return
	end
	feedbackToken += 1
	local token = feedbackToken
	cancelFeedbackTweens()
	vignette.BackgroundTransparency = feedbackConfig.VignetteBackgroundTransparency
	vignetteStroke.Transparency = feedbackConfig.VignetteStrokeTransparency
	vignette.Visible = true
	local info = TweenInfo.new(
		feedbackConfig.VignetteFlashSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)
	local bgTween = TweenService:Create(vignette, info, { BackgroundTransparency = 1 })
	local strokeTween = TweenService:Create(vignetteStroke, info, { Transparency = 1 })
	table.insert(feedbackTweens, bgTween)
	table.insert(feedbackTweens, strokeTween)
	bgTween:Play()
	strokeTween:Play()
	task.delay(feedbackConfig.VignetteFlashSeconds, function()
		if destroyed or token ~= feedbackToken then
			return
		end
		vignette.Visible = false
	end)
end

local function shakeCamera()
	if destroyed then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not humanoid then
		return
	end
	if shakeTween then
		shakeTween:Cancel()
		shakeTween = nil
	end
	local magnitude = feedbackConfig.ShakeMagnitude
	local offset = Vector3.new(
		(math.random() * 2 - 1) * magnitude,
		(math.random() * 2 - 1) * magnitude,
		0
	)
	humanoid.CameraOffset = offset
	local tween = TweenService:Create(
		humanoid,
		TweenInfo.new(feedbackConfig.ShakeDurationSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CameraOffset = Vector3.zero }
	)
	shakeTween = tween
	tween:Play()
end

local function triggerFeedback(kind: string)
	if kind == "Collect" then
		Audio:playSfx("Collect")
	elseif kind == "PadEnter" then
		Audio:playSfx("PadEnter")
	elseif kind == "Deposit" then
		Audio:playSfx("Deposit")
	elseif kind == "Purchase" or kind == "Revive" or kind == "ShieldAbsorb" then
		Audio:playSfx("Purchase")
	elseif kind == "LaserHit" then
		Audio:playSfx("LaserHit")
		flashVignette()
		shakeCamera()
	elseif kind == "SurgeStart" then
		Audio:playSfx("SurgeStart")
		flashVignette()
		shakeCamera()
	end
end

local function playLevelCompleteSfxOnce(levelId: number, roundId: number?)
	if destroyed then
		return
	end
	local resolvedRound = if type(roundId) == "number" then math.floor(roundId) else currentRoundId
	local key = tostring(levelId) .. ":" .. tostring(resolvedRound)
	if winSfxKey == key then
		return
	end
	local now = os.clock()
	if now - lastWinSfxAt < 0.75 then
		return
	end
	winSfxKey = key
	lastWinSfxAt = now
	Audio:playSfx("Milestone")
end

local defaultLevelDef = levelsConfig.Definitions[levelsConfig.DefaultLevel]
local levelTarget: number = if defaultLevelDef then defaultLevelDef.UnlockTarget else 0
remainingSeconds = if defaultLevelDef then defaultLevelDef.ShiftSeconds else 0

local function disconnectConnections(list: { RBXScriptConnection })
	for _, connection in list do
		connection:Disconnect()
	end
	table.clear(list)
end

local function firstNumber(payload: any, keys: { string }): number?
	if type(payload) ~= "table" then
		return nil
	end
	for _, key in keys do
		local value = payload[key]
		if type(value) == "number" and value == value then
			return value
		end
	end
	return nil
end

local function firstBoolean(payload: any, keys: { string }): boolean?
	if type(payload) ~= "table" then
		return nil
	end
	for _, key in keys do
		local value = payload[key]
		if type(value) == "boolean" then
			return value
		end
	end
	return nil
end

local function firstString(payload: any, keys: { string }): string?
	if type(payload) ~= "table" then
		return nil
	end
	for _, key in keys do
		local value = payload[key]
		if type(value) == "string" then
			return value
		end
	end
	return nil
end

local function extractMessage(payload: any): string?
	if type(payload) == "string" then
		if payload ~= "" then
			return payload
		end
		return nil
	end
	if type(payload) ~= "table" then
		return nil
	end
	local text = firstString(payload, { "message", "text", "Message", "Text" })
	if text and text ~= "" then
		return text
	end
	return nil
end

local function targetForLevel(levelId: number): number
	local def = levelsConfig.Definitions[levelId]
	if def then
		return def.UnlockTarget
	end
	return 0
end

local function multiplierForStreak(streak: number): number
	return math.min(
		retentionConfig.MaxMultiplier,
		retentionConfig.BaseMultiplier + retentionConfig.StreakStep * math.max(0, streak)
	)
end

local function formatTimer(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	local minutes = math.floor(total / 60)
	local secs = total % 60
	return string.format(shiftConfig.TimerFormat, minutes, secs)
end

local function getRemoteFolder(): Folder?
	local folder = ReplicatedStorage:FindFirstChild(remotesConfig.FolderName)
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function findRemoteEvent(name: string): RemoteEvent?
	local folder = getRemoteFolder()
	if not folder then
		return nil
	end
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

local function findRemoteFunction(name: string): RemoteFunction?
	local folder = getRemoteFolder()
	if not folder then
		return nil
	end
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteFunction") then
		return remote
	end
	return nil
end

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

local function updateMuteVisual()
	local muted = Audio:isMuted()
	muteButton.Text = if muted then hudConfig.Mute.OffText else hudConfig.Mute.OnText
	muteButton.TextColor3 = if muted then hudConfig.Mute.MutedTextColor else hudConfig.Mute.TextColor
end

local function refreshTimer()
	timerLabel.Text = formatTimer(remainingSeconds)
	local warning = phase == shiftConfig.ActivePhase
		and (surgeActive or remainingSeconds <= shiftConfig.LaserSurgeThresholdSeconds)
	timerLabel.TextColor3 = if warning then hudConfig.Timer.WarningColor else hudConfig.Timer.TextColor
	local showSurge = phase == shiftConfig.ActivePhase and surgeActive
	if surgeLabel.Visible ~= showSurge then
		surgeLabel.Visible = showSurge
	end
end

local function refreshLevelBadge()
	local shownTarget = if levelTarget > 0 then levelTarget else targetForLevel(activeLevel)
	if levelCleared then
		levelBadge.Text = string.format(hudConfig.LevelBadge.TextFormat, activeLevel)
			.. " | "
			.. hudConfig.LevelBadge.ClearedText
		levelBadge.TextColor3 = hudConfig.LevelBadge.ClearedColor
	else
		local progressText = string.format(
			hudConfig.LevelBadge.ProgressFormat,
			math.floor(math.max(0, levelProgress)),
			math.floor(math.max(0, shownTarget))
		)
		levelBadge.Text = string.format(hudConfig.LevelBadge.TextFormat, activeLevel)
			.. " | "
			.. progressText
		levelBadge.TextColor3 = hudConfig.LevelBadge.TextColor
	end
end

local function refreshStreak()
	streakLabel.Text = string.format(retentionConfig.StreakFormat, multiplierForStreak(winStreak))
end

local function refreshOfferVisibility()
	if destroyed then
		return
	end
	local productDef = monetizationConfig.Products.ExtraTime
	local canOffer = not isMenuOpen()
		and phase == shiftConfig.ActivePhase
		and remainingSeconds > 0
		and type(productDef.OfferWindowSeconds) == "number"
		and remainingSeconds <= productDef.OfferWindowSeconds
		and productDef.Id ~= 0
	if extraTimeButton.Visible ~= canOffer then
		extraTimeButton.Visible = canOffer
	end
	extraTimeButton.Active = canOffer and not extraTimeInFlight
end

local function hideSummary()
	summaryToken += 1
	summaryCleared = false
	summaryCard.Visible = false
	summarySoClose.Visible = false
	summaryBonus.Visible = false
	playAgainButton.Active = false
	menuButton.Active = false
	menuButton.Visible = false
	if summaryTween then
		summaryTween:Cancel()
		summaryTween = nil
	end
	summaryScale.Scale = 1
end

local function showNotification(text: string, durationSeconds: number?)
	if destroyed or text == "" then
		return
	end
	if notificationTween then
		notificationTween:Cancel()
		notificationTween = nil
	end
	notificationToken += 1
	local token = notificationToken
	notificationLabel.Text = text
	notificationLabel.BackgroundTransparency = 0.3
	notificationLabel.TextTransparency = 0
	notificationStroke.Transparency = 0.4
	notificationLabel.Visible = true
	local duration = if durationSeconds then durationSeconds else 2.5
	task.delay(duration, function()
		if destroyed or token ~= notificationToken then
			return
		end
		notificationStroke.Transparency = 1
		local tween = TweenService:Create(
			notificationLabel,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1, TextTransparency = 1 }
		)
		notificationTween = tween
		tween:Play()
		task.delay(0.25, function()
			if destroyed or token ~= notificationToken then
				return
			end
			notificationLabel.Visible = false
			notificationLabel.Text = ""
			notificationLabel.BackgroundTransparency = 0.3
			notificationLabel.TextTransparency = 0
			notificationStroke.Transparency = 0.4
			notificationTween = nil
		end)
	end)
end

local function showSummary(
	cashEarned: number,
	coresDeposited: number,
	progress: number,
	target: number,
	bestScore: number,
	newBest: boolean,
	cleared: boolean,
	levelId: number,
	bonusCash: number,
	streakMultiplier: number
)
	if destroyed then
		return
	end
	summaryToken += 1
	local token = summaryToken
	if summaryTween then
		summaryTween:Cancel()
		summaryTween = nil
	end
	summaryScale.Scale = 1
	summaryCleared = cleared
	summaryTitle.Text = if cleared then hudConfig.Summary.LevelCompleteTitle else hudConfig.Summary.TitleText
	summaryClear.Visible = cleared
	summaryClear.Text = if cleared then string.format(shiftConfig.LevelClearedFormat, levelId) else ""
	summaryCash.Text = string.format(hudConfig.Summary.CashEarnedFormat, math.floor(cashEarned))
	summaryCores.Text = string.format(hudConfig.Summary.CoresDepositedFormat, math.floor(coresDeposited))
	summaryProgress.Text = string.format(
		hudConfig.Summary.LevelProgressFormat,
		math.floor(progress),
		math.floor(target)
	)
	local bestText = string.format(hudConfig.Summary.BestScoreFormat, math.floor(bestScore))
	if newBest then
		bestText = bestText .. "  |  " .. hudConfig.Summary.NewBestText
	end
	summaryBest.Text = bestText
	summaryBonus.Visible = cleared
	summaryBonus.Text = if cleared
		then string.format(hudConfig.Summary.BonusStreakFormat, streakMultiplier, math.floor(math.max(0, bonusCash)))
		else ""
	local remaining = math.max(0, math.floor(target - progress))
	local showSoClose = not cleared and remaining > 0
	summarySoClose.Visible = showSoClose
	summarySoClose.Text = if showSoClose
		then string.format(hudConfig.Summary.SoCloseFormat, remaining)
		else ""
	playAgainButton.Text = if cleared then hudConfig.Summary.NextLevelText else hudConfig.Summary.PlayAgainText
	playAgainButton.Visible = true
	playAgainButton.Active = true
	menuButton.Visible = cleared
	menuButton.Active = cleared
	summaryCard.Visible = true

	local pulseInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
	local tween = TweenService:Create(summaryScale, pulseInfo, {
		Scale = 1.03,
	})
	summaryTween = tween
	tween:Play()

	if not cleared then
		task.delay(hudConfig.Summary.DisplaySeconds, function()
			if destroyed or token ~= summaryToken then
				return
			end
			hideSummary()
		end)
	end
end

local function requestExtraTime()
	if destroyed or extraTimeInFlight then
		return
	end
	local productDef = monetizationConfig.Products.ExtraTime
	if productDef.Id == 0 then
		showNotification(monetizationConfig.NoIdLabel)
		return
	end
	local remote = findRemoteFunction(remotesConfig.RequestProductPurchase)
	if not remote then
		showNotification(monetizationConfig.OfferUnavailableMessage)
		return
	end
	extraTimeInFlight = true
	refreshOfferVisibility()
	task.spawn(function()
		local ok, result = pcall(function()
			return remote:InvokeServer(monetizationConfig.ProductKeys.ExtraTime)
		end)
		extraTimeInFlight = false
		if destroyed then
			return
		end
		refreshOfferVisibility()
		if not ok then
			showNotification(monetizationConfig.OfferUnavailableMessage)
			return
		end
		if type(result) ~= "table" or result.allowed ~= true then
			local message = monetizationConfig.OfferUnavailableMessage
			if type(result) == "table"
				and type(result.message) == "string"
				and result.message ~= ""
			then
				message = result.message
			end
			showNotification(message)
			return
		end
		local productId = result.productId
		if type(productId) ~= "number" or productId == 0 then
			showNotification(monetizationConfig.NoIdLabel)
			return
		end
		local promptOk, promptErr = pcall(function()
			MarketplaceService:PromptProductPurchase(player, productId)
		end)
		if not promptOk then
			warn(`[Hud] PromptProductPurchase failed: {tostring(promptErr)}`)
			showNotification(string.format(monetizationConfig.PurchaseFailedFormat, productDef.Name))
		end
	end)
end

local playAgainInFlight = false

local function requestPlayAgain()
	if destroyed or playAgainInFlight then
		return
	end
	local wasCleared = summaryCleared
	local remote = findRemoteEvent(remotesConfig.PlayAgain)
	if not remote then
		remote = findRemoteEvent(remotesConfig.EnteredHeist)
	end
	if not remote then
		hideSummary()
		return
	end
	playAgainInFlight = true
	Audio:playSfx("UiClick")
	hideSummary()

	if wasCleared then
		local nextLevel = math.min(activeLevel + 1, levelsConfig.MaxLevel)
		if nextLevel > unlockedLevel then
			nextLevel = activeLevel
		end
		local selectRemote = findRemoteFunction(remotesConfig.SelectLevel)
		if selectRemote then
			task.spawn(function()
				pcall(function()
					selectRemote:InvokeServer(nextLevel)
				end)
				if destroyed then
					playAgainInFlight = false
					return
				end
				remote:FireServer()
				task.delay(0.5, function()
					playAgainInFlight = false
				end)
			end)
			return
		end
	end

	remote:FireServer()
	task.delay(0.5, function()
		playAgainInFlight = false
	end)
end

local function requestMenu()
	if destroyed then
		return
	end
	Audio:playSfx("UiClick")
	local remote = findRemoteEvent(remotesConfig.PlayAgain)
	if remote then
		remote:FireServer("Menu")
	end
	hideSummary()
	if levelSelect and levelSelect:IsOpen() then
		levelSelect:Hide()
	end
	player:SetAttribute("NeonHeistOpenMenu", true)
end

--[[ Live leaderstats binding ]]
local function disconnectAll(connectionList: { RBXScriptConnection })
	for _, connection in connectionList do
		connection:Disconnect()
	end
	table.clear(connectionList)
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
	if destroyed then
		return
	end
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
	if destroyed then
		return
	end
	disconnectAll(valueConnections)
	disconnectAll(leaderstatsConnections)

	local leaderstats = player:FindFirstChild(hudConfig.LeaderstatsFolderName)
	if leaderstats then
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
	else
		-- No leaderstats yet; refreshValues below uses defaults.
	end

	refreshValues()
end

--[[ Menu-aware visibility ]]
local function updateVisibility()
	if destroyed then
		return
	end
	local shouldShow = not isMenuOpen()
	if shouldShow then
		rebindLeaderstats()
	else
		if levelSelect and levelSelect:IsOpen() then
			levelSelect:Hide()
		end
		hideSummary()
	end
	if gui.Enabled ~= shouldShow then
		gui.Enabled = shouldShow
	end
	refreshOfferVisibility()
end

local function trackMenu()
	if destroyed then
		return
	end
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

--[[ Remote handlers ]]
local function onShiftState(payload: any)
	if destroyed or type(payload) ~= "table" then
		return
	end
	local previousPhase = phase
	local previousSurge = surgeActive
	local nextPhase = firstString(payload, { "phase", "Phase" })
	local remainingValue = firstNumber(payload, {
		"remaining",
		"remainingSeconds",
		"timeRemaining",
		"RemainingSeconds",
	})
	local surgeValue = firstBoolean(payload, { "surgeActive", "isSurgeActive", "SurgeActive" })
	local levelValue = firstNumber(payload, { "activeLevel", "activeLevelId", "levelId", "level" })
	local progressValue = firstNumber(payload, { "levelProgress", "progress", "baseDepositValue" })
	local targetValue = firstNumber(payload, { "levelTarget", "unlockTarget", "target" })
	local clearedValue = firstBoolean(payload, { "levelCleared", "targetCleared", "cleared" })
	local roundValue = firstNumber(payload, { "roundId", "RoundId" })
	if roundValue then
		currentRoundId = math.max(0, math.floor(roundValue))
	end

	if remainingValue then
		remainingSeconds = math.max(0, remainingValue)
	end
	if surgeValue ~= nil then
		surgeActive = surgeValue
	end
	if surgeActive ~= previousSurge then
		Audio:setSurgeActive(surgeActive)
	end
	if levelValue then
		local nextLevel = math.clamp(math.floor(levelValue), 1, levelsConfig.MaxLevel)
		if nextLevel ~= activeLevel then
			activeLevel = nextLevel
			if levelSelect and levelSelect:IsOpen() then
				levelSelect:Hide()
			end
			if not targetValue then
				levelTarget = targetForLevel(activeLevel)
			end
			if not progressValue then
				levelProgress = 0
			end
			if clearedValue == nil then
				levelCleared = false
			end
		end
	end
	if targetValue then
		levelTarget = math.max(0, targetValue)
	end
	if progressValue then
		levelProgress = math.max(0, progressValue)
	end
	if clearedValue ~= nil then
		levelCleared = clearedValue
		if clearedValue then
			playLevelCompleteSfxOnce(activeLevel, currentRoundId)
		end
	end
	if nextPhase then
		phase = nextPhase
	end

	if phase == shiftConfig.ActivePhase and previousPhase ~= shiftConfig.ActivePhase then
		if not progressValue then
			levelProgress = 0
		end
		if clearedValue == nil then
			levelCleared = false
		end
		hideSummary()
	end
	if phase ~= shiftConfig.ActivePhase and levelSelect and levelSelect:IsOpen() then
		levelSelect:Hide()
	end

	refreshTimer()
	refreshLevelBadge()
	refreshOfferVisibility()
end

local function onProfileState(payload: any)
	if destroyed or type(payload) ~= "table" then
		return
	end
	local unlockedValue = firstNumber(payload, { "unlockedLevel", "UnlockedLevel" })
	local activeValue = firstNumber(payload, { "activeLevel", "activeLevelId" })
	local streakValue = firstNumber(payload, { "winStreak", "WinStreak", "streak" })
	local bestScoreValue = firstNumber(payload, { "bestScore", "BestScore" })
	local progressValue = firstNumber(payload, { "roundProgress", "RoundProgress" })
	local targetValue = firstNumber(payload, { "roundTarget", "RoundTarget" })
	local clearedValue = firstBoolean(payload, { "targetCleared", "TargetCleared" })
	local roundValue = firstNumber(payload, { "roundId", "RoundId" })
	if roundValue then
		currentRoundId = math.max(0, math.floor(roundValue))
	end

	if unlockedValue then
		unlockedLevel = math.clamp(math.floor(unlockedValue), 1, levelsConfig.MaxLevel)
	end
	if activeValue then
		activeLevel = math.clamp(math.floor(activeValue), 1, levelsConfig.MaxLevel)
		if levelTarget <= 0 then
			levelTarget = targetForLevel(activeLevel)
		end
	end
	if progressValue then
		levelProgress = math.max(0, progressValue)
	end
	if targetValue then
		levelTarget = math.max(0, targetValue)
	end
	if clearedValue ~= nil then
		levelCleared = clearedValue
		if clearedValue then
			playLevelCompleteSfxOnce(activeLevel, roundValue)
		end
	end
	if streakValue then
		winStreak = math.max(0, math.floor(streakValue))
	end

	local bestTable = payload.bestRoundCash
	if type(bestTable) == "table" then
		for levelId = 1, levelsConfig.MaxLevel do
			local value = bestTable[levelId]
			if type(value) == "number" and value >= 0 then
				bestScores[levelId] = value
			end
		end
	end
	if bestScoreValue and bestScoreValue >= 0 then
		local current = bestScores[activeLevel]
		if not current or bestScoreValue > current then
			bestScores[activeLevel] = bestScoreValue
		end
	end

	levelSelect:SetProfileState({
		unlockedLevel = unlockedLevel,
		activeLevel = activeLevel,
	})
	refreshStreak()
	refreshLevelBadge()
end

local function onRoundSummary(payload: any)
	if destroyed or type(payload) ~= "table" then
		return
	end
	local cashEarned = firstNumber(payload, { "cashEarned", "CashEarned" })
	local coresDeposited = firstNumber(payload, { "coresDeposited", "CoresDeposited" })
	local progressValue = firstNumber(payload, { "levelProgress", "progress", "baseDepositValue" })
	local targetValue = firstNumber(payload, { "levelTarget", "target", "unlockTarget" })
	local clearedValue = firstBoolean(payload, { "levelCleared", "targetCleared", "cleared" })
	local bestScoreValue = firstNumber(payload, { "bestScore", "BestScore" })
	local newBestValue = firstBoolean(payload, { "newBest", "isNewBest", "NewBest" })
	local unlockedValue = firstNumber(payload, { "unlockedLevel", "UnlockedLevel" })
	local activeValue = firstNumber(payload, { "activeLevel", "activeLevelId" })
	local roundValue = firstNumber(payload, { "roundId", "RoundId" })
	local bonusCash = firstNumber(payload, { "bonusCash", "BonusCash", "milestoneBonus" }) or 0
	local streakValue = firstNumber(payload, { "winStreak", "WinStreak", "streak" })
	local streakMultiplierValue = firstNumber(payload, { "streakMultiplier", "StreakMultiplier" })
	if roundValue then
		currentRoundId = math.max(0, math.floor(roundValue))
	end

	if streakValue then
		winStreak = math.max(0, math.floor(streakValue))
		refreshStreak()
	end
	if unlockedValue then
		unlockedLevel = math.clamp(math.floor(unlockedValue), 1, levelsConfig.MaxLevel)
	end
	if activeValue then
		activeLevel = math.clamp(math.floor(activeValue), 1, levelsConfig.MaxLevel)
	end
	if progressValue then
		levelProgress = math.max(0, progressValue)
	end
	if targetValue then
		levelTarget = math.max(0, targetValue)
	end
	if clearedValue ~= nil then
		levelCleared = clearedValue
	end
	local bestScore = if bestScoreValue then bestScoreValue else (bestScores[activeLevel] or 0)
	if bestScore > (bestScores[activeLevel] or 0) then
		bestScores[activeLevel] = bestScore
	end

	levelSelect:SetProfileState({
		unlockedLevel = unlockedLevel,
		activeLevel = activeLevel,
	})
	refreshLevelBadge()
	if levelCleared then
		playLevelCompleteSfxOnce(activeLevel, roundValue)
	end
	local streakMultiplier = if streakMultiplierValue
		then streakMultiplierValue
		else multiplierForStreak(winStreak)
	showSummary(
		cashEarned or 0,
		coresDeposited or 0,
		levelProgress,
		if levelTarget > 0 then levelTarget else targetForLevel(activeLevel),
		bestScore,
		newBestValue == true,
		levelCleared,
		activeLevel,
		bonusCash,
		streakMultiplier
	)
end

local function onNotify(payload: any)
	if destroyed or payload == nil then
		return
	end
	local kind = if type(payload) == "table"
		then firstString(payload, { "kind", "Kind", "type", "Type" })
		else nil
	if kind then
		triggerFeedback(kind)
	end
	local message = extractMessage(payload)
	if message then
		local isLevelToast = kind == "LevelUnlocked" or kind == "LevelCleared" or kind == "LevelLocked"
		showNotification(message, if isLevelToast then 1.5 else nil)
	end
	if type(payload) == "table" then
		local streakValue = firstNumber(payload, { "winStreak", "WinStreak" })
		if streakValue then
			winStreak = math.max(0, math.floor(streakValue))
			refreshStreak()
		end
	end
end

local function onAnnouncement(payload: any)
	local message = extractMessage(payload)
	if message then
		showNotification(message, 3.5)
	end
end

local function onCoreRainState(payload: any)
	if type(payload) == "boolean" then
		if payload then
			showNotification(monetizationConfig.EpicRainAnnouncement, 3.5)
		end
		return
	end
	if type(payload) ~= "table" then
		return
	end
	local active = firstBoolean(payload, { "active", "isActive", "Active" })
	if active == false then
		return
	end
	local message = extractMessage(payload)
	if not message or message == "" then
		message = monetizationConfig.EpicRainAnnouncement
	end
	showNotification(message, 3.5)
end

local function bindRemotes()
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
				bindRemotes()
			end)
		)
	end

	local eventHandlers: { [string]: (any) -> () } = {
		[remotesConfig.ShiftState] = onShiftState,
		[remotesConfig.ProfileState] = onProfileState,
		[remotesConfig.RoundSummary] = onRoundSummary,
		[remotesConfig.Notify] = onNotify,
		[remotesConfig.Announcement] = onAnnouncement,
		[remotesConfig.CoreRainState] = onCoreRainState,
	}
	for eventName, handler in eventHandlers do
		if not boundEventNames[eventName] then
			local remote = folder:FindFirstChild(eventName)
			if remote and remote:IsA("RemoteEvent") then
				boundEventNames[eventName] = true
				table.insert(connections, remote.OnClientEvent:Connect(handler))
			end
		end
	end
end

--[[ Cleanup ]]
local function cleanup()
	if destroyed then
		return
	end
	destroyed = true
	disconnectConnections(connections)
	disconnectConnections(valueConnections)
	disconnectConnections(leaderstatsConnections)
	if menuEnabledConnection then
		menuEnabledConnection:Disconnect()
		menuEnabledConnection = nil
	end
	if summaryTween then
		summaryTween:Cancel()
		summaryTween = nil
	end
	cancelFeedbackTweens()
	vignette.Visible = false
	vignette.BackgroundTransparency = 1
	vignetteStroke.Transparency = 1
	if shakeTween then
		shakeTween:Cancel()
		shakeTween = nil
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
	end
	levelSelect:Destroy()
	if gui.Parent then
		gui:Destroy()
	end
end

--[[ Connections and initial bindings ]]
table.insert(
	connections,
	levelBadge.Activated:Connect(function()
		if destroyed or phase ~= shiftConfig.ActivePhase or isMenuOpen() then
			return
		end
		levelSelect:SetProfileState({
			unlockedLevel = unlockedLevel,
			activeLevel = activeLevel,
		})
		levelSelect:Toggle()
		Audio:playSfx("UiClick")
	end)
)

table.insert(
	connections,
	muteButton.Activated:Connect(function()
		if destroyed then
			return
		end
		Audio:setMuted(not Audio:isMuted())
		updateMuteVisual()
		Audio:playSfx("UiClick")
	end)
)

table.insert(
	connections,
	extraTimeButton.Activated:Connect(function()
		requestExtraTime()
	end)
)

table.insert(
	connections,
	playAgainButton.Activated:Connect(function()
		requestPlayAgain()
	end)
)

table.insert(
	connections,
	menuButton.Activated:Connect(function()
		requestMenu()
	end)
)

table.insert(
	connections,
	player.ChildAdded:Connect(function(child: Instance)
		if child.Name == hudConfig.LeaderstatsFolderName then
			rebindLeaderstats()
		end
	end)
)
table.insert(
	connections,
	player.ChildRemoved:Connect(function(child: Instance)
		if child.Name == hudConfig.LeaderstatsFolderName then
			rebindLeaderstats()
		end
	end)
)
table.insert(
	connections,
	player.DescendantAdded:Connect(function(descendant: Instance)
		local parent = descendant.Parent
		if parent and parent.Name == hudConfig.LeaderstatsFolderName and isStatName(descendant.Name) then
			rebindLeaderstats()
		end
	end)
)
table.insert(
	connections,
	player.DescendantRemoving:Connect(function(descendant: Instance)
		local parent = descendant.Parent
		if parent and parent.Name == hudConfig.LeaderstatsFolderName and isStatName(descendant.Name) then
			rebindLeaderstats()
		end
	end)
)

table.insert(
	connections,
	playerGui.ChildAdded:Connect(function(child: Instance)
		if child.Name == hudConfig.MenuGuiName then
			trackMenu()
		end
	end)
)
table.insert(
	connections,
	playerGui.ChildRemoved:Connect(function(child: Instance)
		if child.Name == hudConfig.MenuGuiName then
			trackMenu()
		end
	end)
)
table.insert(
	connections,
	ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
		if child.Name == remotesConfig.FolderName then
			bindRemotes()
		end
	end)
)

updateMuteVisual()
refreshTimer()
refreshLevelBadge()
refreshStreak()
levelSelect:SetProfileState({
	unlockedLevel = unlockedLevel,
	activeLevel = activeLevel,
})
rebindLeaderstats()
trackMenu()
bindRemotes()
refreshOfferVisibility()

table.insert(
	connections,
	script.Destroying:Connect(function()
		cleanup()
	end)
)
table.insert(
	connections,
	player.Destroying:Connect(function()
		cleanup()
	end)
)
