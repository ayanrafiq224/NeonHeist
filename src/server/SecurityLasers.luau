--!strict
-- SecurityLasers.luau: auto-created moving red Neon laser hazards with level
-- configuration (beam count/speed/reversing phases), a debounced
-- server-authoritative hit penalty, optional surge glow, and full cleanup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local serverRoot = script:FindFirstAncestor("Server") :: Instance
local Remotes = require(serverRoot:WaitForChild("Remotes"))
local DepositZone = require(serverRoot:WaitForChild("DepositZone"))

local function getShiftController(): any
	return require(serverRoot:WaitForChild("ShiftController"))
end

local function getMonetization(): any
	return require(serverRoot:WaitForChild("Monetization"))
end

local function notifyPlayer(player: Player, kind: string, text: string)
	local event = Remotes:getEvent("Notify")
	if event then
		event:FireClient(player, { kind = kind, text = text })
	end
end

type HitHandler = (Player) -> boolean?

local SecurityLasers = {}

local initialized: boolean = false
local lastHitByPlayer: { [Player]: number } = {}
local beamTweens: { [string]: Tween } = {}
local beamPositions: { [string]: { start: Vector3, finish: Vector3 } } = {}
local glowLights: { [string]: PointLight } = {}
local touchConnections: { RBXScriptConnection } = {}
local playerConnections: { RBXScriptConnection } = {}
local hitHandler: HitHandler? = nil
local surgeGlowActive: boolean = false
local lastAppliedSignature: string = ""
local beamFolder: Folder? = nil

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

local function getOrCreateGlow(beam: Part): PointLight
	local existing = beam:FindFirstChild("SurgeGlow")
	if existing and existing:IsA("PointLight") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local light: PointLight = Instance.new("PointLight")
	light.Name = "SurgeGlow"
	local shiftConfig = GameConfig.Shift
	light.Color = shiftConfig.SurgeGlowColor
	light.Brightness = shiftConfig.SurgeGlowIntensity
	light.Range = 10
	light.Enabled = false
	light.Parent = beam
	return light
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

	local shiftController = getShiftController()
	if not shiftController:isHazardActive() then
		return
	end

	local monetization = getMonetization()
	if monetization:consumeLaserShield(player) then
		notifyPlayer(player, "ShieldAbsorb", "Laser Shield absorbed the hit!")
		return
	end

	local revived = monetization:consumeInstantRevive(player)
	if not revived then
		local allowed = true
		if hitHandler then
			local ok, result = pcall(hitHandler, player)
			if ok then
				allowed = result ~= false
			else
				warn(`[SecurityLasers] Hit handler failed for {player.Name}: {tostring(result)}`)
				allowed = false
			end
		end
		if not allowed then
			return
		end

		-- Drop all unbanked carried cores and restore normal speed; Cash is untouched.
		DepositZone:resetCarriedCores(player)
	end

	-- Notify HUD/audio for both normal hits and Instant Revive saves.
	notifyPlayer(player, "LaserHit", "")
	if revived then
		notifyPlayer(player, "Revive", "Instant Revive! Cores & Win Streak kept.")
	end

	local targetCharacter: Model = hitCharacter
	local currentCharacter = player.Character
	if currentCharacter then
		targetCharacter = currentCharacter
	end

	zeroCharacterVelocity(targetCharacter)
	targetCharacter:PivotTo(CFrame.new(config.RespawnPosition))
	zeroCharacterVelocity(targetCharacter)
end

local function cancelBeamTween(beamName: string)
	local tween = beamTweens[beamName]
	if tween then
		tween:Cancel()
		beamTweens[beamName] = nil
	end
end

local function cancelAllTweens()
	for beamName in beamTweens do
		cancelBeamTween(beamName)
	end
	table.clear(beamTweens)
end

local function hideBeam(beam: Part)
	cancelBeamTween(beam.Name)
	beam.Transparency = 1
	beam.CanTouch = false
	local glow = glowLights[beam.Name]
	if glow then
		glow.Enabled = false
	end
end

local function setSurgeGlow(active: boolean)
	if active == surgeGlowActive then
		return
	end
	surgeGlowActive = active
	local shiftConfig = GameConfig.Shift
	for beamName, light in glowLights do
		if light.Parent then
			light.Color = shiftConfig.SurgeGlowColor
			light.Brightness = shiftConfig.SurgeGlowIntensity
			local beam = light.Parent
			if beam and beam:IsA("BasePart") then
				light.Enabled = active and (beam :: BasePart).Transparency < 1
			else
				light.Enabled = false
			end
		else
			glowLights[beamName] = nil
		end
	end
end

local function applyLevel(levelDef: any, surgeActive: boolean?, pathIndexes: { number }?)
	if not initialized then
		return
	end
	local config = GameConfig.SecurityLasers
	local shiftConfig = GameConfig.Shift
	local folder = beamFolder or getOrCreateFolder()
	beamFolder = folder

	local surge = surgeActive == true
	local indexes = pathIndexes or levelDef.BeamPathIndexes
	local laserCount = math.clamp(levelDef.LaserCount or config.BeamCount, 1, config.BeamCount)

	local signature = table.concat(
		{
			tostring(levelDef.Id or 0),
			tostring(laserCount),
			tostring(levelDef.SweepSeconds),
			tostring(levelDef.ReverseAtEndpoints),
			tostring(levelDef.OpposingStartOffset or 0),
			tostring(surge),
			table.concat(indexes, ","),
		},
		"|"
	)
	if signature == lastAppliedSignature then
		return
	end
	lastAppliedSignature = signature

	setSurgeGlow(surge)
	cancelAllTweens()

	local sweepSeconds = if type(levelDef.SweepSeconds) == "number" and levelDef.SweepSeconds > 0
		then levelDef.SweepSeconds
		else config.SweepSeconds
	local effectiveSeconds = sweepSeconds
	if surge then
		effectiveSeconds = sweepSeconds / shiftConfig.LaserSurgeSpeedMultiplier
	end

	local opposingOffset = levelDef.OpposingStartOffset
	local hasOpposing = type(opposingOffset) == "number" and opposingOffset > 0

	-- Hide beams that are not part of the active level.
	local activeNames: { [string]: boolean } = {}
	for order = 1, laserCount do
		local pathIndex = indexes[order]
		if not pathIndex then
			break
		end
		local path = config.BeamPaths[pathIndex]
		if path then
			activeNames[path.Name] = true
		end
	end
	for index = 1, config.BeamCount do
		local path = config.BeamPaths[index]
		if path and not activeNames[path.Name] then
			local beam = folder:FindFirstChild(path.Name)
			if beam and beam:IsA("Part") then
				hideBeam(beam :: Part)
			end
		end
	end

	for order = 1, laserCount do
		local pathIndex = indexes[order]
		if not pathIndex then
			break
		end
		local path = config.BeamPaths[pathIndex]
		if not path then
			continue
		end

		local beam = getOrCreateBeam(folder, path.Name)
		local startPosition = Vector3.new(path.StartPosition.X, config.BeamCenterY, path.StartPosition.Z)
		local endPosition = Vector3.new(path.EndPosition.X, config.BeamCenterY, path.EndPosition.Z)
		local opposing = hasOpposing and (order % 2 == 0)
		if opposing then
			local swap = startPosition
			startPosition = endPosition
			endPosition = swap
		end
		beamPositions[path.Name] = { start = startPosition, finish = endPosition }

		beam.Anchored = true
		beam.CanCollide = config.CanCollide
		beam.CanTouch = config.CanTouch and not (order > laserCount)
		beam.CanQuery = false
		beam.CastShadow = false
		beam.Transparency = 0
		beam.CollisionGroup = config.CollisionGroup
		beam.Material = config.BeamMaterial
		beam.Color = config.BeamColor
		beam.Size = config.BeamSize
		beam.Position = startPosition

		local glow = getOrCreateGlow(beam)
		glowLights[path.Name] = glow
		glow.Color = shiftConfig.SurgeGlowColor
		glow.Brightness = shiftConfig.SurgeGlowIntensity
		glow.Enabled = surge

		local reverses = levelDef.ReverseAtEndpoints ~= false
		local delayTime = 0
		if opposing and hasOpposing and type(opposingOffset) == "number" then
			delayTime = effectiveSeconds * opposingOffset
		end
		local tweenInfo = TweenInfo.new(
			effectiveSeconds,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut,
			-1, -- loop forever
			reverses,
			delayTime
		)
		local tween = TweenService:Create(beam, tweenInfo, {
			Position = endPosition,
		})
		beamTweens[path.Name] = tween
		tween:Play()

		local existingTouch = beam:GetAttribute("NeonLaserTouchConnected")
		if existingTouch ~= true then
			beam:SetAttribute("NeonLaserTouchConnected", true)
			local connection = beam.Touched:Connect(function(hit: BasePart)
				if beam.Transparency >= 1 or not beam.CanTouch then
					return
				end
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
			table.insert(touchConnections, connection)
		end
	end
end

-- Public: Register the server hit handler; returning false denies the penalty.
function SecurityLasers:setHitHandler(handler: HitHandler?)
	hitHandler = handler
end

-- Public: Apply a level definition and surge state to the lasers (idempotent).
function SecurityLasers:applyLevel(levelDef: any, surgeActive: boolean?, pathIndexes: { number }?)
	applyLevel(levelDef, surgeActive, pathIndexes)
end

-- Public: Cancel tweens, disconnect connections, and hide beams.
function SecurityLasers:cleanup()
	cancelAllTweens()
	table.clear(glowLights)
	surgeGlowActive = false
	lastAppliedSignature = ""
	for _, connection in touchConnections do
		connection:Disconnect()
	end
	table.clear(touchConnections)
	for _, connection in playerConnections do
		connection:Disconnect()
	end
	table.clear(playerConnections)
	table.clear(lastHitByPlayer)
	local folder = beamFolder or workspace:FindFirstChild(GameConfig.SecurityLasers.FolderName)
	if folder and folder:IsA("Folder") then
		for _, child in folder:GetChildren() do
			if child:IsA("Part") then
				local part = child :: Part
				part.Transparency = 1
				part.CanTouch = false
				part:SetAttribute("NeonLaserTouchConnected", nil)
				local glow = part:FindFirstChild("SurgeGlow")
				if glow and glow:IsA("PointLight") then
					(glow :: PointLight).Enabled = false
				end
			end
		end
	end
end

--[[
  Public: Initialize the security lasers (idempotent).
  - Get-or-creates Workspace.SecurityLasers with exactly four reusable beams.
  - Applies the default level configuration with no duplicate tweens.
--]]
function SecurityLasers:init()
	if initialized then
		return
	end
	initialized = true

	local config = GameConfig.SecurityLasers
	local folder = getOrCreateFolder()
	beamFolder = folder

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
		elseif child:IsA("Part") then
			local beam = child :: Part
			beam.Anchored = true
			beam.CanCollide = config.CanCollide
			beam.CanQuery = false
			beam.CastShadow = false
			beam.CollisionGroup = config.CollisionGroup
			beam.Material = config.BeamMaterial
			beam.Color = config.BeamColor
			beam.Size = config.BeamSize
			beam.Transparency = 1
			beam.CanTouch = false
			beam:SetAttribute("NeonLaserTouchConnected", nil)
		end
	end

	table.insert(
		playerConnections,
		Players.PlayerRemoving:Connect(function(player: Player)
			lastHitByPlayer[player] = nil
		end)
	)

	local defaultLevel = GameConfig.Levels.Definitions[GameConfig.Levels.DefaultLevel]
	if defaultLevel then
		applyLevel(defaultLevel, false, defaultLevel.BeamPathIndexes)
	end
end

return SecurityLasers
