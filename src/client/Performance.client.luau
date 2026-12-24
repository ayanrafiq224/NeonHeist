--!strict
-- Performance.client.luau: client-local low-end/mobile effect reduction.
-- Classifies the device once (touch/mobile or low graphics quality), disables
-- shadows/bloom/core+laser lights and cast shadows locally, and applies the
-- same reductions to newly added cores/beams/character parts via a bounded
-- event listener. Never hides gameplay objects and requires no server calls.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local perfConfig = GameConfig.Performance

local function readSavedQuality(): (boolean, number?)
	local ok, quality = pcall(function()
		local userSettings: any = UserSettings()
		local gameSettings: any = userSettings:GetService("UserGameSettings")
		return gameSettings.SavedQualityLevel
	end)
	if not ok or typeof(quality) ~= "EnumItem" then
		return false, nil
	end
	local item = quality :: EnumItem
	return true, item.Value
end

local function isReducedProfile(): boolean
	local touchEnabled = UserInputService.TouchEnabled
	if touchEnabled and perfConfig.MobileAlwaysReduced then
		return true
	end
	local ok, qualityValue = readSavedQuality()
	if ok and type(qualityValue) == "number" then
		return qualityValue <= perfConfig.LowEndQualityMax
	end
	return touchEnabled
end

if not isReducedProfile() then
	return
end

local function isInsideInstance(instance: Instance, ancestor: Instance?): boolean
	if not ancestor then
		return false
	end
	local current: Instance? = instance
	while current ~= nil do
		if current == ancestor then
			return true
		end
		current = current.Parent
	end
	return false
end

local function isInManagedFolder(instance: Instance): boolean
	local coreFolder = workspace:FindFirstChild(perfConfig.CoreFolderName)
	if isInsideInstance(instance, coreFolder) then
		return true
	end
	local laserFolder = workspace:FindFirstChild(perfConfig.LaserFolderName)
	return isInsideInstance(instance, laserFolder)
end

local function isCharacterPart(instance: Instance): boolean
	local current: Instance? = instance
	while current ~= nil do
		if current:IsA("Model") and Players:GetPlayerFromCharacter(current :: Model) ~= nil then
			return true
		end
		current = current.Parent
	end
	return false
end

local function applyInstance(instance: Instance)
	if instance:IsA("BasePart") then
		if isInManagedFolder(instance) or isCharacterPart(instance) then
			(instance :: BasePart).CastShadow = false
		end
	elseif instance:IsA("PointLight") and perfConfig.DisableCoreLightsLowEnd then
		if isInManagedFolder(instance) then
			(instance :: PointLight).Enabled = false
		end
	end
end

local function applyExistingDescendants(container: Instance)
	for _, descendant in container:GetDescendants() do
		applyInstance(descendant)
	end
end

-- Apply global client-local lighting reductions.
if perfConfig.DisableGlobalShadowsLowEnd then
	Lighting.GlobalShadows = false
end
if perfConfig.DisableBloomLowEnd then
	for _, descendant in Lighting:GetDescendants() do
		if descendant:IsA("BloomEffect") then
			(descendant :: BloomEffect).Enabled = false
		end
	end
end

-- Apply to existing cores, lasers and character parts.
local coreFolder = workspace:FindFirstChild(perfConfig.CoreFolderName)
if coreFolder then
	applyExistingDescendants(coreFolder)
end
local laserFolder = workspace:FindFirstChild(perfConfig.LaserFolderName)
if laserFolder then
	applyExistingDescendants(laserFolder)
end
for _, player in Players:GetPlayers() do
	local character = player.Character
	if character then
		applyExistingDescendants(character)
	end
end

-- Apply to new cores/beams/characters as they replicate in, event-driven only.
local descendantConnection: RBXScriptConnection? = nil
descendantConnection = workspace.DescendantAdded:Connect(function(descendant: Instance)
	applyInstance(descendant)
end)

local destroyConnection: RBXScriptConnection? = nil
destroyConnection = script.Destroying:Connect(function()
	if descendantConnection then
		descendantConnection:Disconnect()
		descendantConnection = nil
	end
	if destroyConnection then
		destroyConnection:Disconnect()
		destroyConnection = nil
	end
end)
