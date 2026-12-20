--!strict
-- SecurityLasers.luau: auto-created moving red Neon laser hazards with a
-- debounced server-authoritative hit penalty that clears unbanked cores,
-- restores normal walk speed, and returns the player to spawn without
-- touching banked Cash. Tunables live in GameConfig.SecurityLasers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DepositZone = require(script.Parent:WaitForChild("DepositZone"))

local SecurityLasers = {}

local initialized: boolean = false
local lastHitByPlayer: { [Player]: number } = {}
local beamTweens: { Tween } = {}

local function getOrCreateFolder(): Folder
	local config = GameConfig.SecurityLasers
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

local function getOrCreateBeam(parent: Folder, beamName: string): Part
	local existing = parent:FindFirstChild(beamName)
	if existing and existing:IsA("Part") then
		return existing
	end
	if existing then
		existing:Destroy()
	end

	local beam: Part = Instance.new("Part")
	beam.Name = beamName
	beam.Parent = parent
	return beam
end

local function resolvePlayer(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	if not character or not character:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function zeroCharacterVelocity(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			local part = descendant :: BasePart
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function applyHitPenalty(player: Player, hitCharacter: Model)
	local config = GameConfig.SecurityLasers
	local now = os.clock()
	local lastHit = lastHitByPlayer[player]
	if lastHit and now - lastHit < config.HitDebounceSeconds then
		return
	end
	lastHitByPlayer[player] = now

	-- Drop all unbanked carried cores and restore normal speed; Cash is untouched.
	DepositZone:resetCarriedCores(player)

	local targetCharacter: Model = hitCharacter
	local currentCharacter = player.Character
	if currentCharacter then
		targetCharacter = currentCharacter
	end

	zeroCharacterVelocity(targetCharacter)
	targetCharacter:PivotTo(CFrame.new(config.RespawnPosition))
	zeroCharacterVelocity(targetCharacter)
end

--[[
  Public: Initialize the security lasers (idempotent).
  - Get-or-creates Workspace.SecurityLasers with exactly the configured beams.
  - Prunes any unowned children so repeated init creates no duplicates.
  - Starts one reversing sweep tween per beam and connects Touched once.
--]]
function SecurityLasers:init()
	if initialized then
		return
	end
	initialized = true

	local config = GameConfig.SecurityLasers
	local folder = getOrCreateFolder()

	local ownedNames: { [string]: boolean } = {}
	for index = 1, config.BeamCount do
		local path = config.BeamPaths[index]
		if not path then
			break
		end
		ownedNames[path.Name] = true
	end

	for _, child in folder:GetChildren() do
		if not ownedNames[child.Name] then
			child:Destroy()
		end
	end

	for index = 1, config.BeamCount do
		local path = config.BeamPaths[index]
		if not path then
			break
		end

		local beam = getOrCreateBeam(folder, path.Name)
		local startPosition = Vector3.new(path.StartPosition.X, config.BeamCenterY, path.StartPosition.Z)
		local endPosition = Vector3.new(path.EndPosition.X, config.BeamCenterY, path.EndPosition.Z)

		beam.Anchored = true
		beam.CanCollide = config.CanCollide
		beam.CanTouch = config.CanTouch
		beam.CanQuery = false
		beam.CastShadow = false
		beam.Transparency = 0
		beam.CollisionGroup = config.CollisionGroup
		beam.Material = config.BeamMaterial
		beam.Color = config.BeamColor
		beam.Size = config.BeamSize
		beam.Position = startPosition

		local sweepInfo = TweenInfo.new(
			config.SweepSeconds,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			-1, -- loop forever
			true -- reverse back and forth
		)
		local tween = TweenService:Create(beam, sweepInfo, {
			Position = endPosition,
		})
		table.insert(beamTweens, tween)
		tween:Play()

		beam.Touched:Connect(function(hit: BasePart)
			local player = resolvePlayer(hit)
			if not player then
				return
			end
			local character = hit:FindFirstAncestorOfClass("Model")
			if not character or not character:IsA("Model") then
				return
			end
			applyHitPenalty(player, character)
		end)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		lastHitByPlayer[player] = nil
	end)
end

return SecurityLasers
