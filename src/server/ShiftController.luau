--!strict
-- ShiftController.luau: shared server-wide Heist Shift clock, Laser Surge,
-- level lifecycle/selection, deposit streak/milestones, settlement, summary,
-- and zero-loading auto-reset. Single lightweight ~5 Hz tick; no Heartbeat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local serverRoot = script:FindFirstAncestor("Server") :: Instance
local Remotes = require(serverRoot:WaitForChild("Remotes"))
local PlayerData = require(serverRoot:WaitForChild("PlayerData"))

local shiftConfig = GameConfig.Shift
local levelsConfig = GameConfig.Levels
local retentionConfig = GameConfig.Retention

type RoundStats = {
	DepositedCores: number,
	CashEarned: number,
	BaseDepositValue: number,
	BonusCash: number,
	TargetCleared: boolean,
}

type MilestoneTracker = {
	CycleKey: string,
	TotalCores: number,
	Awarded: { [number]: boolean },
}

type MilestoneEvent = {
	Cores: number,
	BonusCash: number,
}

type DepositRecordResult = {
	LevelCleared: boolean,
	UnlockedLevel: number?,
	MilestoneEvents: { MilestoneEvent },
	MilestoneCash: number,
	CashEarned: number,
}

type ShiftPayload = {
	phase: string,
	activeLevel: number,
	remaining: number,
	duration: number,
	surgeActive: boolean,
	roundId: number,
}

local ShiftController = {}

local initialized: boolean = false
local phase: string = shiftConfig.LobbyPhase
local activeLevelId: number = levelsConfig.DefaultLevel
local pendingLevelId: number? = nil
local roundId: number = 0
local durationSeconds: number = 0
local shiftEndClock: number = 0
local remainingSeconds: number = 0
local surgeActive: boolean = false
local tickToken: number = 0
local summaryToken: number = 0

local roundStats: { [Player]: RoundStats } = {}
local milestoneByPlayer: { [Player]: MilestoneTracker } = {}
local enteredRateLimit: { [Player]: number } = {}

local lastBroadcast: { [string]: any } = {
	phase = nil,
	activeLevel = nil,
	remaining = nil,
	surgeActive = nil,
	roundId = nil,
}

local connections: { RBXScriptConnection } = {}

-- Lazy module accessors break require cycles between gameplay adapters.
local function getDepositZone(): any
	return require(serverRoot:WaitForChild("DepositZone"))
end

local function getSecurityLasers(): any
	return require(serverRoot:WaitForChild("SecurityLasers"))
end

local function getCoreSpawner(): any
	return require(serverRoot:WaitForChild("CoreSpawner"))
end

local function clampLevel(levelId: number): number
	local id = math.floor(levelId)
	if id < 1 then
		return 1
	end
	if id > levelsConfig.MaxLevel then
		return levelsConfig.MaxLevel
	end
	return id
end

local function getLevelDef(levelId: number)
	return levelsConfig.Definitions[clampLevel(levelId)] or levelsConfig.Definitions[levelsConfig.DefaultLevel]
end

local function ensureRoundStats(player: Player, reset: boolean?): RoundStats
	local stats = roundStats[player]
	if not stats or reset then
		stats = {
			DepositedCores = 0,
			CashEarned = 0,
			BaseDepositValue = 0,
			BonusCash = 0,
			TargetCleared = false,
		}
		roundStats[player] = stats
	end
	return stats
end

local function streakMultiplier(streak: number): number
	local value = retentionConfig.BaseMultiplier + retentionConfig.StreakStep * streak
	if value > retentionConfig.MaxMultiplier then
		value = retentionConfig.MaxMultiplier
	end
	return value
end

local function getProfileStatePayload(player: Player): { [string]: any }
	local unlockedLevel = PlayerData:getUnlockedLevel(player)
	local bests: { [number]: number } = {}
	for levelId = 1, levelsConfig.MaxLevel do
		bests[levelId] = PlayerData:getBestRoundCash(player, levelId)
	end
	local streak = PlayerData:getWinStreak(player)
	local stats = roundStats[player]
	local activeDef = getLevelDef(activeLevelId)
	local progress = if stats then stats.BaseDepositValue else 0
	local target = activeDef.UnlockTarget
	local cappedProgress = if target > 0 then math.min(progress, target) else progress
	return {
		cash = PlayerData:getCash(player),
		bagLevel = PlayerData:getBagLevel(player),
		speedLevel = PlayerData:getSpeedLevel(player),
		unlockedLevel = unlockedLevel,
		activeLevel = activeLevelId,
		bestRoundCash = bests,
		winStreak = streak,
		streakMultiplier = streakMultiplier(streak),
		roundProgress = cappedProgress,
		roundTarget = target,
		targetCleared = stats ~= nil and stats.TargetCleared or false,
		phase = phase,
		roundId = roundId,
	}
end

local function sendProfile(player: Player)
	if not PlayerData:isReady(player) then
		return
	end
	local event = Remotes:getEvent("ProfileState")
	if event then
		event:FireClient(player, getProfileStatePayload(player))
	end
end

local function broadcastProfiles()
	for _, player in Players:GetPlayers() do
		sendProfile(player)
	end
end

local function sendNotify(player: Player, kind: string, text: string)
	local event = Remotes:getEvent("Notify")
	if event then
		event:FireClient(player, { kind = kind, text = text })
	end
end

local function buildShiftPayload(): ShiftPayload
	local displayed = math.ceil(remainingSeconds)
	if displayed < 0 then
		displayed = 0
	end
	return {
		phase = phase,
		activeLevel = activeLevelId,
		remaining = displayed,
		duration = math.floor(durationSeconds),
		surgeActive = surgeActive,
		roundId = roundId,
	}
end

local function broadcastShiftState(force: boolean?)
	local payload = buildShiftPayload()
	if not force then
		if lastBroadcast.phase == payload.phase
			and lastBroadcast.activeLevel == payload.activeLevel
			and lastBroadcast.remaining == payload.remaining
			and lastBroadcast.surgeActive == payload.surgeActive
			and lastBroadcast.roundId == payload.roundId
		then
			return
		end
	end
	lastBroadcast.phase = payload.phase
	lastBroadcast.activeLevel = payload.activeLevel
	lastBroadcast.remaining = payload.remaining
	lastBroadcast.surgeActive = payload.surgeActive
	lastBroadcast.roundId = payload.roundId
	local event = Remotes:getEvent("ShiftState")
	if event then
		event:FireAllClients(payload)
	end
end

local function applyActiveLasers()
	local def = getLevelDef(activeLevelId)
	local ok, err = pcall(function()
		getSecurityLasers():applyLevel(def, surgeActive, def.BeamPathIndexes)
	end)
	if not ok then
		warn(`[ShiftController] Failed to apply laser level: {tostring(err)}`)
	end
end

local function refreshSurge()
	local shouldSurge = phase == shiftConfig.ActivePhase
		and remainingSeconds <= shiftConfig.LaserSurgeThresholdSeconds
	if shouldSurge ~= surgeActive then
		surgeActive = shouldSurge
		applyActiveLasers()
		if surgeActive then
			for _, player in Players:GetPlayers() do
				sendNotify(player, "SurgeStart", shiftConfig.SurgeIndicatorText)
			end
		end
	end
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

local function teleportToRespawn(player: Player)
	local character = player.Character
	if not character then
		return
	end
	zeroCharacterVelocity(character)
	character:PivotTo(CFrame.new(shiftConfig.RespawnPosition))
	zeroCharacterVelocity(character)
end

local function currentCycleKey(): string
	local offset = retentionConfig.MilestoneResetUtcHour * 3600
	return os.date("!%Y-%m-%d", os.time() - offset)
end

local function getMilestoneTracker(player: Player): MilestoneTracker
	local cycleKey = currentCycleKey()
	local tracker = milestoneByPlayer[player]
	if not tracker or tracker.CycleKey ~= cycleKey then
		tracker = {
			CycleKey = cycleKey,
			TotalCores = 0,
			Awarded = {},
		}
		milestoneByPlayer[player] = tracker
	end
	return tracker
end

local function processMilestones(player: Player, depositedCount: number): ({ MilestoneEvent }, number)
	local tracker = getMilestoneTracker(player)
	tracker.TotalCores += depositedCount
	local events: { MilestoneEvent } = {}
	local totalCredited = 0

	for _, milestone in retentionConfig.Milestones do
		if tracker.TotalCores >= milestone.Cores and not tracker.Awarded[milestone.Cores] then
			tracker.Awarded[milestone.Cores] = true
			local credited = PlayerData:addCash(player, milestone.BonusCash, "Milestone")
			totalCredited += credited
			table.insert(events, {
				Cores = milestone.Cores,
				BonusCash = credited,
			})
		end
	end

	return events, totalCredited
end

local function unlockNextForPlayer(player: Player, clearedLevelId: number): number?
	if clearedLevelId >= levelsConfig.MaxLevel then
		return nil
	end
	local nextLevel = clearedLevelId + 1
	local currentUnlocked = PlayerData:getUnlockedLevel(player)
	if nextLevel <= currentUnlocked then
		return nil
	end
	PlayerData:setUnlockedLevel(player, nextLevel)
	if pendingLevelId == nil then
		pendingLevelId = nextLevel
	end
	local text = string.format(shiftConfig.LevelUnlockedFormat, nextLevel)
	sendNotify(player, "LevelUnlocked", text)
	sendProfile(player)
	return nextLevel
end

local function getSummaryEvent()
	return Remotes:getEvent("RoundSummary")
end

local function settlePlayer(player: Player, levelDef: any): { [string]: any }
	if not PlayerData:isReady(player) then
		return {}
	end
	local stats = ensureRoundStats(player)
	local zone = getDepositZone()

	local carriedValue = zone:getCarriedValue(player)
	local settleBase = math.floor(carriedValue * shiftConfig.UndepositedSettleRatio)
	local settledCash = 0
	if settleBase > 0 then
		settledCash = PlayerData:addCash(player, settleBase, "Settlement")
		stats.CashEarned += settledCash
	end
	zone:resetCarriedCores(player)

	local target = levelDef.UnlockTarget
	local rawProgress = stats.BaseDepositValue
	local levelCleared: boolean
	if levelDef.Id == 1 then
		levelCleared = true
	else
		levelCleared = rawProgress >= target
	end
	if levelCleared then
		stats.TargetCleared = true
	end

	local unlockedLevel: number? = nil
	if levelCleared then
		unlockedLevel = unlockNextForPlayer(player, levelDef.Id)
	end

	local newBest, bestScore = PlayerData:updateBestRoundCash(player, levelDef.Id, stats.CashEarned)
	local cappedProgress = if target > 0 then math.min(rawProgress, target) else rawProgress
	local streak = PlayerData:getWinStreak(player)

	local payload = {
		roundId = roundId,
		activeLevel = levelDef.Id,
		cashEarned = stats.CashEarned,
		coresDeposited = stats.DepositedCores,
		levelProgress = cappedProgress,
		levelTarget = target,
		levelCleared = levelCleared,
		bestScore = bestScore,
		newBest = newBest,
		unlockedLevel = PlayerData:getUnlockedLevel(player),
		unlockedNow = unlockedLevel,
		bonusCash = stats.BonusCash,
		winStreak = streak,
		streakMultiplier = streakMultiplier(streak),
	}
	local event = getSummaryEvent()
	if event then
		event:FireClient(player, payload)
	end
	sendProfile(player)
	return payload
end

local function finishSummary()
	if phase ~= shiftConfig.SummaryPhase then
		return
	end
	summaryToken += 1

	local okCleanup, cleanupErr = pcall(function()
		getCoreSpawner():cleanup()
	end)
	if not okCleanup then
		warn(`[ShiftController] Core cleanup failed: {tostring(cleanupErr)}`)
	end

	local zone = getDepositZone()
	for _, player in Players:GetPlayers() do
		zone:resetCarriedCores(player)
		teleportToRespawn(player)
	end
	table.clear(roundStats)

	if #Players:GetPlayers() == 0 then
		phase = shiftConfig.LobbyPhase
		surgeActive = false
		remainingSeconds = 0
		broadcastShiftState(true)
		return
	end

	local nextLevel = pendingLevelId or activeLevelId
	pendingLevelId = nil
	activeLevelId = clampLevel(nextLevel)
	ShiftController:startShift(activeLevelId)
end

local function endShift()
	if phase ~= shiftConfig.ActivePhase then
		return
	end
	phase = shiftConfig.SummaryPhase
	tickToken += 1
	remainingSeconds = 0
	surgeActive = false
	applyActiveLasers()
	broadcastShiftState(true)

	local levelDef = getLevelDef(activeLevelId)
	local anyCleared = false
	for _, player in Players:GetPlayers() do
		local payload = settlePlayer(player, levelDef)
		if payload.levelCleared == true then
			anyCleared = true
		end
	end

	if anyCleared then
		-- Pause cleanly on level target completion until NEXT LEVEL or MENU is chosen.
		summaryToken += 1
		return
	end

	summaryToken += 1
	local token = summaryToken
	task.delay(shiftConfig.SummarySeconds, function()
		if token ~= summaryToken or phase ~= shiftConfig.SummaryPhase then
			return
		end
		finishSummary()
	end)
end

local function returnToLobby()
	summaryToken += 1
	tickToken += 1
	phase = shiftConfig.LobbyPhase
	pendingLevelId = nil
	remainingSeconds = 0
	durationSeconds = 0
	surgeActive = false

	local okCleanup, cleanupErr = pcall(function()
		getCoreSpawner():cleanup()
	end)
	if not okCleanup then
		warn(`[ShiftController] Core cleanup failed: {tostring(cleanupErr)}`)
	end

	local zone = getDepositZone()
	for _, player in Players:GetPlayers() do
		zone:resetCarriedCores(player)
		teleportToRespawn(player)
	end
	table.clear(roundStats)
	applyActiveLasers()
	broadcastShiftState(true)
	broadcastProfiles()
end

local function startTickLoop()
	tickToken += 1
	local token = tickToken
	task.spawn(function()
		while token == tickToken and phase == shiftConfig.ActivePhase do
			remainingSeconds = math.max(0, shiftEndClock - os.clock())
			if remainingSeconds <= 0 then
				remainingSeconds = 0
				endShift()
				break
			end
			refreshSurge()
			broadcastShiftState(false)
			task.wait(shiftConfig.TickSeconds)
		end
	end)
end

-- Public: Start a fresh Active shift on the given level.
function ShiftController:startShift(levelId: number)
	local def = getLevelDef(levelId)
	activeLevelId = def.Id
	phase = shiftConfig.ActivePhase
	roundId += 1
	durationSeconds = def.ShiftSeconds
	shiftEndClock = os.clock() + durationSeconds
	remainingSeconds = durationSeconds
	surgeActive = false
	pendingLevelId = nil
	table.clear(roundStats)
	for _, player in Players:GetPlayers() do
		ensureRoundStats(player)
	end
	applyActiveLasers()
	broadcastShiftState(true)
	broadcastProfiles()
	startTickLoop()
end

-- Public: Extend the active shift by `seconds` (used by +15s Extra Time).
function ShiftController:extendTime(seconds: number): boolean
	if phase ~= shiftConfig.ActivePhase then
		return false
	end
	if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 then
		return false
	end
	shiftEndClock += seconds
	durationSeconds += seconds
	remainingSeconds = math.max(0, shiftEndClock - os.clock())
	refreshSurge()
	broadcastShiftState(true)
	return true
end

-- Public: Accessors.
function ShiftController:getPhase(): string
	return phase
end

function ShiftController:getActiveLevel(): number
	return activeLevelId
end

function ShiftController:getRoundId(): number
	return roundId
end

function ShiftController:getPendingLevel(): number?
	return pendingLevelId
end

function ShiftController:getRemaining(): number
	return remainingSeconds
end

function ShiftController:isSurgeActive(): boolean
	return surgeActive
end

function ShiftController:isHazardActive(): boolean
	return phase == shiftConfig.ActivePhase
end

function ShiftController:canDeposit(): boolean
	return phase == shiftConfig.ActivePhase
end

function ShiftController:getSerializableShiftState(): ShiftPayload
	return buildShiftPayload()
end

function ShiftController:sendProfileState(player: Player)
	sendProfile(player)
end

-- Public: Record a qualifying deposit for round stats, milestones, and level clear.
function ShiftController:recordDeposit(
	player: Player,
	depositedCount: number,
	baseValue: number,
	baseCash: number,
	milestoneCash: number?
): DepositRecordResult
	local result: DepositRecordResult = {
		LevelCleared = false,
		UnlockedLevel = nil,
		MilestoneEvents = {},
		MilestoneCash = 0,
		CashEarned = 0,
	}
	if phase ~= shiftConfig.ActivePhase then
		return result
	end
	if not PlayerData:isReady(player) then
		return result
	end
	if type(depositedCount) ~= "number" or depositedCount < 1 then
		return result
	end

	local stats = ensureRoundStats(player)
	local count = math.floor(depositedCount)
	local base = if type(baseValue) == "number" and baseValue > 0 then math.floor(baseValue) else 0
	local cash = if type(baseCash) == "number" and baseCash > 0 then math.floor(baseCash) else 0

	stats.DepositedCores += count
	stats.BaseDepositValue += base
	stats.CashEarned += cash

	local events, totalMilestoneCash = processMilestones(player, count)
	result.MilestoneEvents = events
	result.MilestoneCash = totalMilestoneCash
	if totalMilestoneCash > 0 then
		stats.CashEarned += totalMilestoneCash
	elseif type(milestoneCash) == "number" and milestoneCash > 0 then
		stats.CashEarned += math.floor(milestoneCash)
		result.MilestoneCash = math.floor(milestoneCash)
	end
	stats.BonusCash += result.MilestoneCash

	local def = getLevelDef(activeLevelId)
	if def.Id >= 2 and not stats.TargetCleared and stats.BaseDepositValue >= def.UnlockTarget then
		stats.TargetCleared = true
		result.LevelCleared = true
		result.UnlockedLevel = unlockNextForPlayer(player, def.Id)
	end

	result.CashEarned = stats.CashEarned
	sendProfile(player)
	if result.LevelCleared then
		endShift()
	end
	return result
end

-- Public: Laser hit callback; returns false when hazards are inactive.
function ShiftController:onLaserHit(player: Player): boolean
	if phase ~= shiftConfig.ActivePhase then
		return false
	end
	if not PlayerData:isReady(player) then
		return true
	end
	PlayerData:setWinStreak(player, 0)
	sendNotify(player, "StreakReset", string.format(retentionConfig.StreakFormat, retentionConfig.BaseMultiplier))
	sendProfile(player)
	return true
end

-- Public: Validate and apply a player's level selection.
function ShiftController:selectLevel(player: Player, requestedLevel: any): { [string]: any }
	if not PlayerData:isReady(player) then
		return { allowed = false, message = "Loading profile", activeLevel = activeLevelId }
	end
	if type(requestedLevel) ~= "number" or requestedLevel ~= math.floor(requestedLevel) then
		return { allowed = false, message = "Invalid level", activeLevel = activeLevelId }
	end
	local levelId = requestedLevel :: number
	if levelId < 1 or levelId > levelsConfig.MaxLevel or not levelsConfig.Definitions[levelId] then
		return { allowed = false, message = "Invalid level", activeLevel = activeLevelId }
	end

	local def = levelsConfig.Definitions[levelId]
	local unlocked = PlayerData:getUnlockedLevel(player)
	if levelId > unlocked then
		local message = string.format(levelsConfig.LockedTextFormat, def.UnlockTarget)
		sendNotify(player, "LevelLocked", message)
		return { allowed = false, message = message, activeLevel = activeLevelId }
	end

	pendingLevelId = levelId
	if phase == shiftConfig.LobbyPhase then
		activeLevelId = levelId
		broadcastShiftState(true)
	elseif phase == shiftConfig.SummaryPhase then
		-- pendingLevelId is consumed by finishSummary
		broadcastShiftState(false)
	end
	broadcastProfiles()
	return {
		allowed = true,
		message = nil,
		activeLevel = if phase == shiftConfig.LobbyPhase then activeLevelId else (if phase == shiftConfig.SummaryPhase then levelId else activeLevelId),
		pendingLevel = levelId,
	}
end

local function handleEnteredHeist(player: Player)
	local now = os.clock()
	local last = enteredRateLimit[player]
	if last and now - last < 0.5 then
		return
	end
	enteredRateLimit[player] = now

	if not PlayerData:isReady(player) then
		PlayerData:waitForProfile(player, 3)
	end
	if player.Parent == nil then
		return
	end

	if phase == shiftConfig.LobbyPhase then
		local unlocked = clampLevel(PlayerData:getUnlockedLevel(player))
		activeLevelId = unlocked
		ensureRoundStats(player)
		ShiftController:startShift(activeLevelId)
	elseif phase == shiftConfig.ActivePhase then
		ensureRoundStats(player)
		sendProfile(player)
		broadcastShiftState(true)
	else
		ensureRoundStats(player)
		sendProfile(player)
	end
end

local function onProfileReadyForPlayer(player: Player)
	if not PlayerData:isReady(player) then
		return
	end
	if phase == shiftConfig.LobbyPhase then
		activeLevelId = clampLevel(PlayerData:getUnlockedLevel(player))
		broadcastShiftState(true)
	end
	sendProfile(player)
end

-- Public: Initialize ShiftController (idempotent).
function ShiftController:init()
	if initialized then
		return
	end
	initialized = true

	local enteredEvent = Remotes:getEvent("EnteredHeist")
	if enteredEvent then
		table.insert(
			connections,
			enteredEvent.OnServerEvent:Connect(function(player: Player)
				handleEnteredHeist(player)
			end)
		)
	end

	local playAgainEvent = Remotes:getEvent("PlayAgain")
	if playAgainEvent then
		table.insert(
			connections,
			playAgainEvent.OnServerEvent:Connect(function(player: Player, action: any)
				local now = os.clock()
				local last = enteredRateLimit[player]
				if last and now - last < 0.5 then
					return
				end
				enteredRateLimit[player] = now
				if action == "Menu" then
					returnToLobby()
					return
				end
				if phase ~= shiftConfig.SummaryPhase then
					return
				end
				finishSummary()
			end)
		)
	end

	local selectFunction = Remotes:getFunction("SelectLevel")
	if selectFunction then
		selectFunction.OnServerInvoke = function(player: Player, requestedLevel: any)
			return ShiftController:selectLevel(player, requestedLevel)
		end
	end

	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			PlayerData:onProfileReady(player, onProfileReadyForPlayer)
		end)
	)

	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			roundStats[player] = nil
			milestoneByPlayer[player] = nil
			enteredRateLimit[player] = nil
			if #Players:GetPlayers() <= 1 then
				if phase == shiftConfig.ActivePhase then
					phase = shiftConfig.LobbyPhase
					tickToken += 1
					surgeActive = false
					remainingSeconds = 0
				elseif phase == shiftConfig.SummaryPhase then
					summaryToken += 1
					phase = shiftConfig.LobbyPhase
				end
			end
		end)
	)

	for _, player in Players:GetPlayers() do
		PlayerData:onProfileReady(player, onProfileReadyForPlayer)
	end
end

return ShiftController
