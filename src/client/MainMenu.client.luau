--!strict
-- MainMenu.client.luau: per-player dark glass cyber menu with tagline, ordered
-- hype status feed, fixed-height panel with stable ActionSlot, loading bar
-- collapsing into a pulsing white-on-gradient ENTER HEIST CTA, pill-shaped
-- Shop/Codes/Settings buttons with a non-blocking Coming Soon toast,
-- Scriptable arena showcase camera, movement lock, CoreGui Chat hide/restore,
-- and ENTER HEIST handoff. All state is client-local; no remotes are used.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local menuConfig = GameConfig.Menu
local style = menuConfig.Style
local levelsConfig = GameConfig.Levels
local remotesConfig = GameConfig.Remotes
local mobileConfig = GameConfig.Mobile

local LevelSelect = require(script.Parent:WaitForChild("LevelSelect"))
local ShopPanel = require(script.Parent:WaitForChild("ShopPanel"))

local levelSelect = LevelSelect.getOrCreate(playerGui)
local shopPanel = ShopPanel.getOrCreate(playerGui)

-- Per-client session state
local menuOpen = true
local loadingComplete = false
local transitioning = false
local cleanedUp = false
local chatHidden = false
local toastToken = 0
local enteredHeistFired = false
local enteredHeistRemote: RemoteEvent? = nil

local loadingTween: Tween? = nil
local barCollapseTween: Tween? = nil
local buttonShowTween: Tween? = nil
local cameraTween: Tween? = nil
local fadeTween: Tween? = nil
local pulseTween: Tween? = nil
local toastTween: Tween? = nil
local secondaryTweens: { Tween } = {}
local characterAddedConnection: RBXScriptConnection? = nil
local cameraSubjectConnection: RBXScriptConnection? = nil
local loadingCompletedConnection: RBXScriptConnection? = nil
local destroyingConnection: RBXScriptConnection? = nil
local guiDestroyingConnection: RBXScriptConnection? = nil
local scriptDestroyingConnection: RBXScriptConnection? = nil
local menuOpenConnection: RBXScriptConnection? = nil
local movementLockConnections: { RBXScriptConnection } = {}
local hookedHumanoid: Humanoid? = nil

--[[ CoreGui chat visibility ]]
local function setChatEnabled(enabled: boolean)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, enabled)
	end)
end

local function hideChat()
	if chatHidden then
		return
	end
	chatHidden = true
	setChatEnabled(false)
end

local function restoreChat()
	if not chatHidden then
		return
	end
	chatHidden = false
	setChatEnabled(true)
end

--[[ Overlay construction ]]
local gui = Instance.new("ScreenGui")
gui.Name = "MainMenuGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Enabled = true
gui.Parent = playerGui

-- Full-screen subtly dimmed backdrop; GroupTransparency fades the whole overlay on ENTER HEIST.
local root = Instance.new("CanvasGroup")
root.Name = "Root"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = style.BackdropColor
root.BackgroundTransparency = style.BackdropTransparency
root.BorderSizePixel = 0
root.GroupTransparency = 0
root.Parent = gui

-- Dark translucent top bar/vignette framing the panel without obscuring the arena.
if menuConfig.ShowTopBar then
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, style.TopBarHeight)
	topBar.Position = UDim2.fromScale(0, 0)
	topBar.BackgroundColor3 = style.TopBarColor
	topBar.BackgroundTransparency = 0
	topBar.BorderSizePixel = 0
	topBar.Parent = root

	local topBarGradient = Instance.new("UIGradient")
	topBarGradient.Rotation = 90
	topBarGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, style.TopBarTransparency),
		NumberSequenceKeypoint.new(0.72, style.TopBarTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	topBarGradient.Parent = topBar
end

-- Centered fixed-height rounded dark-glass panel
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.new(0.52, 0, 0, menuConfig.PanelHeight)
panel.AutomaticSize = Enum.AutomaticSize.None
panel.BackgroundColor3 = Color3.new(1, 1, 1)
panel.BackgroundTransparency = 0.08
panel.BorderSizePixel = 0
panel.Parent = root

local panelSizeConstraint = Instance.new("UISizeConstraint")
panelSizeConstraint.MinSize = Vector2.new(300, 0)
panelSizeConstraint.MaxSize = Vector2.new(560, math.huge)
panelSizeConstraint.Parent = panel

local panelPadding = Instance.new("UIPadding")
panelPadding.PaddingTop = UDim.new(0, 24)
panelPadding.PaddingBottom = UDim.new(0, 24)
panelPadding.PaddingLeft = UDim.new(0, 24)
panelPadding.PaddingRight = UDim.new(0, 24)
panelPadding.Parent = panel

local panelLayout = Instance.new("UIListLayout")
panelLayout.FillDirection = Enum.FillDirection.Vertical
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
panelLayout.VerticalAlignment = Enum.VerticalAlignment.Center
panelLayout.Padding = UDim.new(0, 12)
panelLayout.Parent = panel

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = style.PanelCornerRadius
panelCorner.Parent = panel

local panelGradient = Instance.new("UIGradient")
panelGradient.Color = ColorSequence.new(style.PanelGradientTop, style.PanelGradientBottom)
panelGradient.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = style.AccentColor
panelStroke.Thickness = style.PanelStrokeThickness
panelStroke.Transparency = style.PanelStrokeTransparency
panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
panelStroke.Parent = panel

local title = Instance.new("TextLabel")
title.Name = "Title"
title.LayoutOrder = 1
title.BackgroundTransparency = 1
title.BorderSizePixel = 0
title.Size = UDim2.new(0.92, 0, 0, 52)
title.Font = Enum.Font.GothamBold
title.Text = menuConfig.Title
title.TextColor3 = style.TitleColor
title.TextScaled = true
title.TextWrapped = true
title.TextXAlignment = Enum.TextXAlignment.Center
title.TextYAlignment = Enum.TextYAlignment.Center
title.Parent = panel

local tagline = Instance.new("TextLabel")
tagline.Name = "Tagline"
tagline.LayoutOrder = 2
tagline.BackgroundTransparency = 1
tagline.BorderSizePixel = 0
tagline.Size = UDim2.new(0.94, 0, 0, 40)
tagline.Font = Enum.Font.Gotham
tagline.Text = menuConfig.Tagline
tagline.TextColor3 = style.TaglineColor
tagline.TextScaled = true
tagline.TextWrapped = true
tagline.TextXAlignment = Enum.TextXAlignment.Center
tagline.TextYAlignment = Enum.TextYAlignment.Center
tagline.Parent = panel

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "HypeStatus"
statusLabel.LayoutOrder = 3
statusLabel.BackgroundTransparency = 1
statusLabel.BorderSizePixel = 0
statusLabel.Size = UDim2.new(0.9, 0, 0, 24)
statusLabel.Font = Enum.Font.Code
statusLabel.Text = menuConfig.HypeMessages[1]
statusLabel.TextColor3 = style.StatusColor
statusLabel.TextScaled = true
statusLabel.TextWrapped = true
statusLabel.TextXAlignment = Enum.TextXAlignment.Center
statusLabel.TextYAlignment = Enum.TextYAlignment.Center
statusLabel.Parent = panel

-- Fixed-height action slot so the loading bar and ENTER HEIST CTA share one stable space.
local actionSlot = Instance.new("Frame")
actionSlot.Name = "ActionSlot"
actionSlot.LayoutOrder = 4
actionSlot.Size = UDim2.new(0.86, 0, 0, menuConfig.ActionSlotHeight)
actionSlot.BackgroundTransparency = 1
actionSlot.BorderSizePixel = 0
actionSlot.ClipsDescendants = false
actionSlot.Parent = panel

local loadingTrack = Instance.new("Frame")
loadingTrack.Name = "LoadingTrack"
loadingTrack.AnchorPoint = Vector2.new(0.5, 0.5)
loadingTrack.Position = UDim2.fromScale(0.5, 0.5)
loadingTrack.Size = UDim2.new(1, 0, 0, 16)
loadingTrack.BackgroundColor3 = style.LoadingTrackColor
loadingTrack.BackgroundTransparency = 0
loadingTrack.BorderSizePixel = 0
loadingTrack.ClipsDescendants = true
loadingTrack.Parent = actionSlot

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = loadingTrack

local trackStroke = Instance.new("UIStroke")
trackStroke.Color = style.AccentColor
trackStroke.Thickness = 1
trackStroke.Transparency = 0.4
trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
trackStroke.Parent = loadingTrack

local loadingFill = Instance.new("Frame")
loadingFill.Name = "Fill"
loadingFill.Size = UDim2.fromScale(0, 1)
loadingFill.BackgroundColor3 = Color3.new(1, 1, 1)
loadingFill.BackgroundTransparency = 0
loadingFill.BorderSizePixel = 0
loadingFill.Parent = loadingTrack

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = loadingFill

local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new(style.LoadingBarStartColor, style.LoadingBarEndColor)
fillGradient.Rotation = 0
fillGradient.Parent = loadingFill

local playButton = Instance.new("TextButton")
playButton.Name = "PlayButton"
playButton.AnchorPoint = Vector2.new(0.5, 0.5)
playButton.Position = UDim2.fromScale(0.5, 0.5)
playButton.Size = UDim2.new(1, 0, 0, 48)
playButton.BackgroundColor3 = Color3.new(1, 1, 1)
playButton.BackgroundTransparency = 1
playButton.BorderSizePixel = 0
playButton.AutoButtonColor = false
playButton.Font = Enum.Font.GothamBold
playButton.Text = menuConfig.PlayButtonText
playButton.TextColor3 = style.PrimaryTextColor
playButton.TextTransparency = 1
playButton.TextScaled = true
playButton.Visible = false
playButton.Parent = actionSlot

local playCorner = Instance.new("UICorner")
playCorner.CornerRadius = UDim.new(0, 14)
playCorner.Parent = playButton

local playGradient = Instance.new("UIGradient")
playGradient.Color = ColorSequence.new(style.PrimaryGradientStart, style.PrimaryGradientEnd)
playGradient.Parent = playButton

local playStroke = Instance.new("UIStroke")
playStroke.Color = style.AccentColor
playStroke.Thickness = style.PanelStrokeThickness
playStroke.Transparency = 1
playStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
playStroke.Parent = playButton

local playTextStroke = Instance.new("UIStroke")
playTextStroke.Name = "TextStroke"
playTextStroke.Color = style.PrimaryTextStrokeColor
playTextStroke.Thickness = style.PrimaryTextStrokeThickness
playTextStroke.Transparency = 1
playTextStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
playTextStroke.Parent = playButton

local playScale = Instance.new("UIScale")
playScale.Scale = 1
playScale.Parent = playButton

local toastLabel = Instance.new("TextLabel")
toastLabel.Name = "Toast"
toastLabel.LayoutOrder = 7
toastLabel.Size = UDim2.new(0.9, 0, 0, 28)
toastLabel.BackgroundColor3 = style.ToastColor
toastLabel.BackgroundTransparency = 1
toastLabel.BorderSizePixel = 0
toastLabel.Font = Enum.Font.GothamBold
toastLabel.Text = menuConfig.ComingSoonText
toastLabel.TextColor3 = style.ToastTextColor
toastLabel.TextTransparency = 1
toastLabel.TextScaled = true
toastLabel.TextXAlignment = Enum.TextXAlignment.Center
toastLabel.TextYAlignment = Enum.TextYAlignment.Center
toastLabel.Visible = false
toastLabel.Parent = panel

--[[ Menu feedback helpers ]]
local function cancelToastTween()
	if toastTween then
		toastTween:Cancel()
		toastTween = nil
	end
end

local function showComingSoon()
	if cleanedUp then
		return
	end

	toastToken += 1
	local token = toastToken
	cancelToastTween()

	toastLabel.Text = menuConfig.ComingSoonText
	toastLabel.Visible = true

	local fadeInInfo = TweenInfo.new(
		menuConfig.ToastFadeSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)
	local fadeIn = TweenService:Create(toastLabel, fadeInInfo, {
		TextTransparency = 0,
		BackgroundTransparency = 0,
	})
	toastTween = fadeIn
	fadeIn:Play()

	task.delay(menuConfig.ToastVisibleSeconds, function()
		if cleanedUp or token ~= toastToken or toastLabel.Parent == nil then
			return
		end

		cancelToastTween()
		local fadeOutInfo = TweenInfo.new(
			menuConfig.ToastFadeSeconds,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
		local fadeOut = TweenService:Create(toastLabel, fadeOutInfo, {
			TextTransparency = 1,
			BackgroundTransparency = 1,
		})
		toastTween = fadeOut
		fadeOut.Completed:Once(function(playbackState: Enum.PlaybackState)
			if playbackState == Enum.PlaybackState.Completed and token == toastToken then
				toastLabel.Visible = false
			end
		end)
		fadeOut:Play()
	end)
end

local function startPulse()
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end

	playScale.Scale = 1
	local pulseInfo = TweenInfo.new(
		style.PulseSeconds,
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut,
		-1, -- loop forever while the menu is open
		true -- reverse back and forth
	)
	local tween = TweenService:Create(playScale, pulseInfo, {
		Scale = style.PulseScale,
	})
	pulseTween = tween
	tween:Play()
end

-- Secondary menu buttons (Shop, Codes, Settings) with a non-blocking toast.
-- Row space is reserved from the start; buttons themselves stay hidden until loading completes.
local secondaryRow = Instance.new("Frame")
secondaryRow.Name = "SecondaryRow"
secondaryRow.LayoutOrder = 6
secondaryRow.Size = UDim2.new(0.9, 0, 0, 36)
secondaryRow.BackgroundTransparency = 1
secondaryRow.BorderSizePixel = 0
secondaryRow.Parent = panel

local secondaryLayout = Instance.new("UIListLayout")
secondaryLayout.FillDirection = Enum.FillDirection.Horizontal
secondaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
secondaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
secondaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
secondaryLayout.Padding = UDim.new(0, 8)
secondaryLayout.Parent = secondaryRow

local secondaryButtons: { TextButton } = {}
local secondaryStrokes: { UIStroke } = {}

for index, label in menuConfig.SecondaryButtons do
	local buttonLabel = label
	local secondaryButton = Instance.new("TextButton")
	secondaryButton.Name = "SecondaryButton" .. tostring(index)
	secondaryButton.LayoutOrder = index
	secondaryButton.Size = UDim2.new(0.3, 0, 1, 0)
	secondaryButton.BackgroundColor3 = style.SecondaryColor
	secondaryButton.BackgroundTransparency = 1
	secondaryButton.BorderSizePixel = 0
	secondaryButton.AutoButtonColor = false
	secondaryButton.Font = Enum.Font.GothamSemibold
	secondaryButton.Text = buttonLabel
	secondaryButton.TextColor3 = style.SecondaryTextColor
	secondaryButton.TextTransparency = 1
	secondaryButton.TextScaled = true
	secondaryButton.Visible = false
	secondaryButton.Parent = secondaryRow

	local secondaryCorner = Instance.new("UICorner")
	secondaryCorner.CornerRadius = style.SecondaryCornerRadius
	secondaryCorner.Parent = secondaryButton

	local secondaryStroke = Instance.new("UIStroke")
	secondaryStroke.Color = style.SecondaryStrokeColor
	secondaryStroke.Thickness = style.SecondaryStrokeThickness
	secondaryStroke.Transparency = 1
	secondaryStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	secondaryStroke.Parent = secondaryButton

	local isShopButton = string.lower(buttonLabel) == "shop"
	secondaryButton.Activated:Connect(function()
		if isShopButton then
			if cleanedUp or not loadingComplete then
				return
			end
			levelSelect:Hide()
			shopPanel:Show()
		else
			showComingSoon()
		end
	end)

	table.insert(secondaryButtons, secondaryButton)
	table.insert(secondaryStrokes, secondaryStroke)
end

-- Shared level selection panel trigger; revealed with the secondary pills.
local levelSelectButton = Instance.new("TextButton")
levelSelectButton.Name = "LevelSelectButton"
levelSelectButton.LayoutOrder = 5
levelSelectButton.Size = UDim2.new(0.66, 0, 0, 34)
levelSelectButton.BackgroundColor3 = style.SecondaryColor
levelSelectButton.BackgroundTransparency = 1
levelSelectButton.BorderSizePixel = 0
levelSelectButton.AutoButtonColor = false
levelSelectButton.Font = Enum.Font.GothamSemibold
levelSelectButton.Text = levelsConfig.PanelTitle
levelSelectButton.TextColor3 = style.SecondaryTextColor
levelSelectButton.TextTransparency = 1
levelSelectButton.TextScaled = true
levelSelectButton.Visible = false
levelSelectButton.Parent = panel

local levelSelectCorner = Instance.new("UICorner")
levelSelectCorner.CornerRadius = style.SecondaryCornerRadius
levelSelectCorner.Parent = levelSelectButton

local levelSelectStroke = Instance.new("UIStroke")
levelSelectStroke.Color = style.SecondaryStrokeColor
levelSelectStroke.Thickness = style.SecondaryStrokeThickness
levelSelectStroke.Transparency = 1
levelSelectStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
levelSelectStroke.Parent = levelSelectButton

levelSelectButton.Activated:Connect(function()
	if cleanedUp or not loadingComplete then
		return
	end
	shopPanel:Hide()
	levelSelect:Toggle()
end)

--[[ Helpers ]]
local function getCurrentHumanoid(): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:IsA("Humanoid") then
		return humanoid :: Humanoid
	end
	return nil
end

local function getCamera(): Camera?
	return workspace.CurrentCamera
end

local function disconnectConnection(connection: RBXScriptConnection?)
	if connection then
		connection:Disconnect()
	end
end

--[[ Camera showcase ]]
local function applyCameraSubject(): boolean
	local camera = getCamera()
	if not camera then
		return false
	end
	local humanoid = getCurrentHumanoid()
	if humanoid then
		camera.CameraSubject = humanoid
		return true
	end
	return false
end

local function restoreDefaultCamera()
	if cameraTween then
		cameraTween:Cancel()
		cameraTween = nil
	end

	disconnectConnection(cameraSubjectConnection)
	cameraSubjectConnection = nil

	local camera = getCamera()
	if not camera then
		return
	end

	camera.CameraType = Enum.CameraType.Custom
	if applyCameraSubject() then
		return
	end

	-- Character or Humanoid not ready yet: attach once it appears, safely.
	cameraSubjectConnection = player.CharacterAdded:Connect(function(character: Model)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			humanoid = character:WaitForChild("Humanoid", 5)
		end
		if humanoid and humanoid:IsA("Humanoid") then
			local currentCamera = getCamera()
			if currentCamera then
				currentCamera.CameraType = Enum.CameraType.Custom
				currentCamera.CameraSubject = humanoid
			end
		end
		disconnectConnection(cameraSubjectConnection)
		cameraSubjectConnection = nil
	end)
end

local function startCameraShowcase()
	local camera = getCamera()
	if not camera then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(menuConfig.Camera.StartPosition, menuConfig.Camera.LookAt)

	local swayInfo = TweenInfo.new(
		menuConfig.Camera.SwaySeconds,
		Enum.EasingStyle.Sine,
		Enum.EasingDirection.InOut,
		-1, -- loop forever while the menu is open
		true -- reverse back and forth
	)
	local tween = TweenService:Create(camera, swayInfo, {
		CFrame = CFrame.lookAt(menuConfig.Camera.EndPosition, menuConfig.Camera.LookAt),
	})
	cameraTween = tween
	tween:Play()
end

--[[ Movement suppression ]]
local function clearMovementLockHooks()
	for _, connection in movementLockConnections do
		connection:Disconnect()
	end
	table.clear(movementLockConnections)
	hookedHumanoid = nil
end

local function lockHumanoidSpeed(humanoid: Humanoid)
	if not menuOpen or cleanedUp then
		return
	end
	if humanoid.WalkSpeed ~= menuConfig.LockedWalkSpeed then
		humanoid.WalkSpeed = menuConfig.LockedWalkSpeed
	end
	if humanoid.JumpPower ~= menuConfig.LockedJumpPower then
		humanoid.JumpPower = menuConfig.LockedJumpPower
	end
end

-- Keep the lock authoritative even if the server applies spawn walk speed while the menu is open.
local function hookMovementLock(humanoid: Humanoid)
	lockHumanoidSpeed(humanoid)
	if hookedHumanoid == humanoid then
		return
	end
	clearMovementLockHooks()
	hookedHumanoid = humanoid

	local function onHumanoidChanged()
		lockHumanoidSpeed(humanoid)
	end

	table.insert(movementLockConnections, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(onHumanoidChanged))
	table.insert(movementLockConnections, humanoid:GetPropertyChangedSignal("JumpPower"):Connect(onHumanoidChanged))
end

local function applyMovementLock()
	if not menuOpen then
		return
	end

	local humanoid = getCurrentHumanoid()
	if humanoid then
		hookMovementLock(humanoid)
	end
end

local function restoreMovement()
	menuOpen = false
	clearMovementLockHooks()

	local humanoid = getCurrentHumanoid()
	if humanoid then
		humanoid.WalkSpeed = menuConfig.DefaultWalkSpeed
		humanoid.JumpPower = menuConfig.DefaultJumpPower
	end
end

--[[ EnteredHeist handoff signal (sent once, gracefully no-op if missing) ]]
local function resolveEnteredHeistRemote(): RemoteEvent?
	if enteredHeistRemote and enteredHeistRemote.Parent then
		return enteredHeistRemote
	end
	enteredHeistRemote = nil
	local folder = ReplicatedStorage:FindFirstChild(remotesConfig.FolderName)
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local remote = folder:FindFirstChild(remotesConfig.EnteredHeist)
	if remote and remote:IsA("RemoteEvent") then
		enteredHeistRemote = remote
		return remote
	end
	return nil
end

local function fireEnteredHeistOnce()
	if enteredHeistFired then
		return
	end
	enteredHeistFired = true
	local remote = resolveEnteredHeistRemote()
	if remote then
		remote:FireServer()
		return
	end
	task.spawn(function()
		local folderOk, folder = pcall(function()
			return ReplicatedStorage:WaitForChild(remotesConfig.FolderName, 5)
		end)
		if not folderOk or not folder or not folder:IsA("Folder") then
			return
		end
		local childOk, child = pcall(function()
			return folder:WaitForChild(remotesConfig.EnteredHeist, 5)
		end)
		if not childOk or not child or not child:IsA("RemoteEvent") then
			return
		end
		enteredHeistRemote = child
		child:FireServer()
	end)
end

--[[ Idempotent cleanup ]]
local function cleanup()
	if cleanedUp then
		return
	end
	cleanedUp = true
	menuOpen = false
	levelSelect:Hide()
	shopPanel:Destroy()

	restoreChat()

	if loadingTween then
		loadingTween:Cancel()
		loadingTween = nil
	end

	if barCollapseTween then
		barCollapseTween:Cancel()
		barCollapseTween = nil
	end

	if buttonShowTween then
		buttonShowTween:Cancel()
		buttonShowTween = nil
	end

	if fadeTween then
		fadeTween:Cancel()
		fadeTween = nil
	end

	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end

	for _, tween in secondaryTweens do
		tween:Cancel()
	end
	table.clear(secondaryTweens)

	cancelToastTween()
	clearMovementLockHooks()

	restoreDefaultCamera()

	disconnectConnection(characterAddedConnection)
	characterAddedConnection = nil

	disconnectConnection(loadingCompletedConnection)
	loadingCompletedConnection = nil

	disconnectConnection(destroyingConnection)
	destroyingConnection = nil

	disconnectConnection(guiDestroyingConnection)
	guiDestroyingConnection = nil

	disconnectConnection(scriptDestroyingConnection)
	scriptDestroyingConnection = nil

	disconnectConnection(menuOpenConnection)
	menuOpenConnection = nil

	if gui and gui.Parent then
		gui:Destroy()
	end
end

--[[ ENTER HEIST handoff and fade ]]
local function onPlayActivated()
	if not loadingComplete or transitioning or cleanedUp then
		return
	end

	-- Synchronously close the gate so duplicate/repeated activations are ignored.
	transitioning = true
	restoreChat()
	restoreMovement() -- immediately restores humanoid speeds if a character exists
	restoreDefaultCamera() -- immediately returns control to default Custom camera

	local fadeInfo = TweenInfo.new(
		menuConfig.FadeOutSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.InOut
	)
	local tween = TweenService:Create(root, fadeInfo, { GroupTransparency = 1 })
	fadeTween = tween
	tween.Completed:Once(function(playbackState: Enum.PlaybackState)
		if playbackState == Enum.PlaybackState.Completed then
			fadeTween = nil
			fireEnteredHeistOnce()
			menuOpen = false
			transitioning = false
			if pulseTween then
				pulseTween:Cancel()
				pulseTween = nil
			end
			playScale.Scale = 1
			cancelToastTween()
			levelSelect:Hide()
			shopPanel:Hide()
			root.GroupTransparency = 1
			gui.Enabled = false
		end
	end)
	tween:Play()
end

--[[ Return-to-menu support (HUD MENU button sets the player attribute) ]]
local function reopenMenu()
	if cleanedUp or not gui or not gui.Parent then
		return
	end
	if player:GetAttribute("NeonHeistOpenMenu") == true then
		player:SetAttribute("NeonHeistOpenMenu", false)
	end
	levelSelect:Hide()
	shopPanel:Hide()
	enteredHeistFired = false
	transitioning = false
	if fadeTween then
		fadeTween:Cancel()
		fadeTween = nil
	end
	root.GroupTransparency = 0
	playButton.Visible = true
	playButton.BackgroundTransparency = 0
	playButton.TextTransparency = 0
	playStroke.Transparency = style.PanelStrokeTransparency
	playTextStroke.Transparency = style.PrimaryTextStrokeTransparency
	menuOpen = true
	gui.Enabled = true
	hideChat()
	applyMovementLock()
	restoreDefaultCamera()
	startCameraShowcase()
	startPulse()
end

menuOpenConnection = player:GetAttributeChangedSignal("NeonHeistOpenMenu"):Connect(function()
	if player:GetAttribute("NeonHeistOpenMenu") == true then
		reopenMenu()
	end
end)

playButton.Activated:Connect(function()
	onPlayActivated()
end)

playButton.MouseEnter:Connect(function()
	playStroke.Thickness = style.HoverStrokeThickness
	playStroke.Transparency = style.HoverStrokeTransparency
end)

playButton.MouseLeave:Connect(function()
	playStroke.Thickness = style.PanelStrokeThickness
	playStroke.Transparency = style.PanelStrokeTransparency
end)

--[[ Loading bar, hype status feed, and staged ready reveal ]]
local function revealSecondaryButtons()
	local showInfo = TweenInfo.new(
		style.SecondaryShowSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)
	for index, button in secondaryButtons do
		if cleanedUp or button.Parent == nil then
			return
		end
		local stroke = secondaryStrokes[index]
		button.Visible = true
		local tween = TweenService:Create(button, showInfo, {
			BackgroundTransparency = style.SecondaryTransparency,
			TextTransparency = 0,
		})
		table.insert(secondaryTweens, tween)
		tween:Play()
		if stroke then
			local strokeTween = TweenService:Create(stroke, showInfo, {
				Transparency = style.SecondaryStrokeTransparency,
			})
			table.insert(secondaryTweens, strokeTween)
			strokeTween:Play()
		end
	end

	if cleanedUp or levelSelectButton.Parent == nil then
		return
	end
	levelSelectButton.Visible = true
	local levelButtonTween = TweenService:Create(levelSelectButton, showInfo, {
		BackgroundTransparency = style.SecondaryTransparency,
		TextTransparency = 0,
	})
	table.insert(secondaryTweens, levelButtonTween)
	levelButtonTween:Play()
	local levelStrokeTween = TweenService:Create(levelSelectStroke, showInfo, {
		Transparency = style.SecondaryStrokeTransparency,
	})
	table.insert(secondaryTweens, levelStrokeTween)
	levelStrokeTween:Play()
end

local function revealPlayButton()
	playButton.Visible = true
	local showInfo = TweenInfo.new(
		style.ButtonShowSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)
	local tween = TweenService:Create(playButton, showInfo, {
		BackgroundTransparency = 0,
		TextTransparency = 0,
	})
	buttonShowTween = tween
	tween:Play()

	local strokeTween = TweenService:Create(playStroke, showInfo, {
		Transparency = style.PanelStrokeTransparency,
	})
	table.insert(secondaryTweens, strokeTween)
	strokeTween:Play()

	local textStrokeTween = TweenService:Create(playTextStroke, showInfo, {
		Transparency = style.PrimaryTextStrokeTransparency,
	})
	table.insert(secondaryTweens, textStrokeTween)
	textStrokeTween:Play()
end

local function collapseLoadingBar()
	local hideInfo = TweenInfo.new(
		style.BarHideSeconds,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.InOut
	)
	local tween = TweenService:Create(loadingTrack, hideInfo, {
		Size = UDim2.new(0, 0, 0, 16),
		BackgroundTransparency = 1,
	})
	barCollapseTween = tween
	tween:Play()

	local strokeTween = TweenService:Create(trackStroke, hideInfo, {
		Transparency = 1,
	})
	table.insert(secondaryTweens, strokeTween)
	strokeTween:Play()
end

local function startLoading()
	statusLabel.Text = menuConfig.HypeMessages[1]

	task.delay(menuConfig.HypeMessageIntervalSeconds, function()
		if cleanedUp or statusLabel.Parent == nil then
			return
		end
		if loadingComplete then
			return
		end
		statusLabel.Text = menuConfig.HypeMessages[2]
	end)

	local fillInfo = TweenInfo.new(menuConfig.LoadingDurationSeconds, Enum.EasingStyle.Linear)
	local tween = TweenService:Create(loadingFill, fillInfo, {
		Size = UDim2.fromScale(1, 1),
	})
	loadingTween = tween

	loadingCompletedConnection = tween.Completed:Connect(function(playbackState: Enum.PlaybackState)
		if playbackState ~= Enum.PlaybackState.Completed or cleanedUp then
			return
		end

		statusLabel.Text = menuConfig.HypeMessages[3]
		loadingComplete = true
		loadingTween = nil

		-- Swap the loading bar for ENTER HEIST in place, then reveal secondary pills.
		collapseLoadingBar()
		revealPlayButton()
		startPulse()
		task.delay(style.ButtonShowSeconds, function()
			if cleanedUp or not menuOpen then
				return
			end
			revealSecondaryButtons()
		end)

		disconnectConnection(loadingCompletedConnection)
		loadingCompletedConnection = nil
	end)

	tween:Play()
end

--[[ Startup ]]
hideChat()
applyMovementLock()
local existingMobileControls = playerGui:FindFirstChild(mobileConfig.GuiName)
if existingMobileControls and existingMobileControls:IsA("ScreenGui") then
	existingMobileControls.Enabled = false
end

characterAddedConnection = player.CharacterAdded:Connect(function(character: Model)
	if not menuOpen or cleanedUp then
		return
	end

	-- This handler intentionally does not block the join flow; the menu stays usable
	-- even if the character (or its Humanoid) is not ready yet.
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if not menuOpen or cleanedUp then
		return
	end

	local typedHumanoid = humanoid :: Humanoid
	hookMovementLock(typedHumanoid)

	-- Keep the Scriptable showcase camera authoritative if the character loaded late.
	local camera = getCamera()
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
end)

destroyingConnection = player.Destroying:Connect(function()
	levelSelect:Destroy()
	shopPanel:Destroy()
	cleanup()
end)

guiDestroyingConnection = gui.Destroying:Connect(function()
	cleanup()
end)

scriptDestroyingConnection = script.Destroying:Connect(function()
	levelSelect:Destroy()
	shopPanel:Destroy()
	cleanup()
end)

startCameraShowcase()
startLoading()
