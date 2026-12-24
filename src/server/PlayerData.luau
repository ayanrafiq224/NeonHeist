--!strict
-- PlayerData.luau: single server authority for persisted player profiles and
-- Cash/economy mutations. Loads/saves via DataStoreService with bounded retry
-- and backoff, serialized per-player saves, periodic saves, PlayerRemoving save,
-- and BindToClose flush, with an in-memory fallback when persistence fails.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

type PlayerProfile = {
	Version: number,
	Cash: number,
	BagLevel: number,
	SpeedLevel: number,
	UnlockedLevel: number,
	BestRoundCash: { [number]: number },
	WinStreak: number,
}

type SessionState = {
	Profile: PlayerProfile,
	Loaded: boolean,
	Ready: boolean,
	CanSave: boolean,
	IsMemoryOnly: boolean,
	Dirty: boolean,
	Version: number,
	SavedVersion: number,
	SaveInFlight: boolean,
	SaveRequested: boolean,
	Removed: boolean,
}

type ReadyCallback = (Player, PlayerProfile) -> ()
type MultiplierProvider = (Player, string) -> number
type AddCashOptions = { ignoreMultiplier: boolean? }

local persistenceConfig = GameConfig.Persistence
local retentionConfig = GameConfig.Retention
local levelsConfig = GameConfig.Levels
local upgradesConfig = GameConfig.Upgrades

local MAX_LEVEL: number = levelsConfig.MaxLevel
local MAX_BAG_LEVEL: number = #upgradesConfig.BagUpgradePad.LevelValues
local MAX_SPEED_LEVEL: number = math.floor(
	(upgradesConfig.SpeedUpgradePad.MaxBaseWalkSpeed - GameConfig.Core.Carry.BaseWalkSpeed)
		/ upgradesConfig.SpeedUpgradePad.SpeedBonusPerLevel
)
if MAX_SPEED_LEVEL < 0 then
	MAX_SPEED_LEVEL = 0
end

local PlayerData = {}

local initialized: boolean = false
local sessions: { [Player]: SessionState } = {}
local readyCallbacks: { [Player]: { ReadyCallback } } = {}
local dataStore: DataStore? = nil
local dataStoreChecked: boolean = false
local cashMultiplierProvider: MultiplierProvider? = nil
local leaveSavesInFlight: number = 0
local shuttingDown: boolean = false

local function getDataStore(): DataStore?
	if dataStoreChecked then
		return dataStore
	end
	dataStoreChecked = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(persistenceConfig.DataStoreName)
	end)
	if ok and result then
		dataStore = result :: DataStore
	else
		warn(`[PlayerData] {persistenceConfig.StudioFallbackMessage}`)
		dataStore = nil
	end
	return dataStore
end

local function defaultProfile(): PlayerProfile
	local best: { [number]: number } = {}
	for levelId = 1, MAX_LEVEL do
		best[levelId] = 0
	end
	return {
		Version = persistenceConfig.ProfileVersion,
		Cash = GameConfig.StartingCash,
		BagLevel = 0,
		SpeedLevel = 0,
		UnlockedLevel = levelsConfig.DefaultLevel,
		BestRoundCash = best,
		WinStreak = 0,
	}
end

local function copyProfile(profile: PlayerProfile): PlayerProfile
	local best: { [number]: number } = {}
	for levelId = 1, MAX_LEVEL do
		best[levelId] = profile.BestRoundCash[levelId] or 0
	end
	return {
		Version = profile.Version,
		Cash = profile.Cash,
		BagLevel = profile.BagLevel,
		SpeedLevel = profile.SpeedLevel,
		UnlockedLevel = profile.UnlockedLevel,
		BestRoundCash = best,
		WinStreak = profile.WinStreak,
	}
end

local function sanitizeNumber(value: any, default: number, min: number, max: number): number
	if type(value) ~= "number" then
		return default
	end
	local num = value :: number
	if num ~= num or num == math.huge or num == -math.huge then
		return default
	end
	num = math.floor(num)
	if num < min then
		return min
	end
	if num > max then
		return max
	end
	return num
end

local function sanitizeProfile(raw: any): PlayerProfile
	local profile = defaultProfile()
	if type(raw) ~= "table" then
		return profile
	end
	local data = raw :: { [any]: any }

	profile.Version = persistenceConfig.ProfileVersion
	profile.Cash = sanitizeNumber(data.Cash, profile.Cash, 0, math.huge)
	profile.BagLevel = sanitizeNumber(data.BagLevel, profile.BagLevel, 0, MAX_BAG_LEVEL)
	profile.SpeedLevel = sanitizeNumber(data.SpeedLevel, profile.SpeedLevel, 0, MAX_SPEED_LEVEL)
	profile.UnlockedLevel = sanitizeNumber(data.UnlockedLevel, profile.UnlockedLevel, 1, MAX_LEVEL)
	profile.WinStreak = sanitizeNumber(data.WinStreak, profile.WinStreak, 0, math.huge)

	local rawBest = data.BestRoundCash
	if type(rawBest) == "table" then
		for levelId = 1, MAX_LEVEL do
			local value = (rawBest :: { [any]: any })[levelId]
			profile.BestRoundCash[levelId] = sanitizeNumber(value, 0, 0, math.huge)
		end
	end
	return profile
end

local function serializeProfile(profile: PlayerProfile): { [string]: any }
	local best: { [number]: number } = {}
	for levelId = 1, MAX_LEVEL do
		best[levelId] = profile.BestRoundCash[levelId] or 0
	end
	return {
		Version = persistenceConfig.ProfileVersion,
		Cash = profile.Cash,
		BagLevel = profile.BagLevel,
		SpeedLevel = profile.SpeedLevel,
		UnlockedLevel = profile.UnlockedLevel,
		BestRoundCash = best,
		WinStreak = profile.WinStreak,
	}
end

local function profileKey(player: Player): string
	return persistenceConfig.ProfileKeyPrefix .. tostring(player.UserId)
end

local function ensureCashMirror(player: Player, profile: PlayerProfile)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		if player.Parent == nil then
			return
		end
		local folder: Folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder
	end
	local cash = leaderstats:FindFirstChild("Cash")
	if cash and cash:IsA("IntValue") then
		cash.Value = math.floor(profile.Cash)
		return
	end
	if cash then
		cash:Destroy()
	end
	local cashValue: IntValue = Instance.new("IntValue")
	cashValue.Name = "Cash"
	cashValue.Value = math.floor(profile.Cash)
	cashValue.Parent = leaderstats
end

local function markDirty(state: SessionState)
	state.Dirty = true
	state.Version += 1
end

local function loadRaw(key: string): (boolean, any)
	local store = getDataStore()
	if not store then
		return false, nil
	end
	local lastError: any = nil
	for attempt = 1, persistenceConfig.MaxLoadAttempts do
		local ok, result = pcall(function()
			return store:GetAsync(key)
		end)
		if ok then
			return true, result
		end
		lastError = result
		if attempt < persistenceConfig.MaxLoadAttempts then
			task.wait(
				persistenceConfig.BaseRetrySeconds
					* persistenceConfig.BackoffMultiplier ^ (attempt - 1)
			)
		end
	end
	warn(`[PlayerData] Failed to load profile {key}: {tostring(lastError)}`)
	return false, nil
end

local function saveWithRetries(snapshot: PlayerProfile, key: string): boolean
	local store = getDataStore()
	if not store then
		return false
	end
	local payload = serializeProfile(snapshot)
	local lastError: any = nil
	for attempt = 1, persistenceConfig.MaxSaveAttempts do
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(_oldValue: any)
				return payload
			end)
		end)
		if ok then
			return true
		end
		lastError = err
		if attempt < persistenceConfig.MaxSaveAttempts then
			task.wait(
				persistenceConfig.BaseRetrySeconds
					* persistenceConfig.BackoffMultiplier ^ (attempt - 1)
			)
		end
	end
	warn(`[PlayerData] Failed to save profile {key}: {tostring(lastError)}`)
	return false
end

local function requestSave(player: Player, state: SessionState)
	if state.Removed or not state.CanSave or state.IsMemoryOnly or not state.Loaded then
		return
	end
	state.SaveRequested = true
	if state.SaveInFlight then
		return
	end
	state.SaveInFlight = true
	local key = profileKey(player)
	task.spawn(function()
		while not state.Removed do
			if not state.SaveRequested and state.Version <= state.SavedVersion then
				break
			end
			state.SaveRequested = false
			local snapshotVersion = state.Version
			local snapshot = copyProfile(state.Profile)
			local ok = saveWithRetries(snapshot, key)
			if ok then
				if snapshotVersion > state.SavedVersion then
					state.SavedVersion = snapshotVersion
				end
				if state.SavedVersion >= state.Version then
					state.Dirty = false
				end
			else
				break
			end
			if state.Version <= state.SavedVersion then
				break
			end
		end
		state.SaveInFlight = false
		if state.SaveRequested and not state.Removed then
			requestSave(player, state)
		end
	end)
end

local function invokeReadyCallbacks(player: Player, state: SessionState)
	local callbacks = readyCallbacks[player]
	if not callbacks then
		return
	end
	local snapshot = table.clone(callbacks)
	for _, callback in snapshot do
		local ok, err = pcall(callback, player, state.Profile)
		if not ok then
			warn(`[PlayerData] Profile-ready callback failed for {player.Name}: {tostring(err)}`)
		end
	end
end

local function loadSession(player: Player, state: SessionState)
	local key = profileKey(player)
	local ok, raw = loadRaw(key)
	if state.Removed or sessions[player] ~= state then
		return
	end
	if ok then
		state.Profile = sanitizeProfile(raw)
		state.Loaded = true
		state.CanSave = true
		state.IsMemoryOnly = false
	else
		state.Profile = defaultProfile()
		state.Loaded = true
		state.CanSave = false
		state.IsMemoryOnly = true
		warn(`[PlayerData] {persistenceConfig.StudioFallbackMessage} ({player.Name})`)
	end
	state.Version = 0
	state.SavedVersion = 0
	state.Dirty = false
	state.Ready = true
	ensureCashMirror(player, state.Profile)
	invokeReadyCallbacks(player, state)
end

local function onPlayerAdded(player: Player)
	local state: SessionState = {
		Profile = defaultProfile(),
		Loaded = false,
		Ready = false,
		CanSave = false,
		IsMemoryOnly = false,
		Dirty = false,
		Version = 0,
		SavedVersion = 0,
		SaveInFlight = false,
		SaveRequested = false,
		Removed = false,
	}
	sessions[player] = state
	ensureCashMirror(player, state.Profile)
	task.spawn(function()
		loadSession(player, state)
	end)
end

local function onPlayerRemoving(player: Player)
	local state = sessions[player]
	if not state then
		readyCallbacks[player] = nil
		return
	end
	state.Removed = true
	sessions[player] = nil
	readyCallbacks[player] = nil

	if state.CanSave and not state.IsMemoryOnly and state.Loaded and state.Version > state.SavedVersion then
		local snapshot = copyProfile(state.Profile)
		local key = profileKey(player)
		leaveSavesInFlight += 1
		task.spawn(function()
			saveWithRetries(snapshot, key)
			leaveSavesInFlight -= 1
		end)
	end
end

local function startPeriodicSaveLoop()
	task.spawn(function()
		while not shuttingDown do
			task.wait(persistenceConfig.PeriodicSaveSeconds)
			if shuttingDown then
				break
			end
			for player, state in sessions do
				if state.Ready and not state.Removed and state.CanSave and not state.IsMemoryOnly then
					if state.Dirty or state.Version > state.SavedVersion then
						requestSave(player, state)
					end
				end
			end
		end
	end)
end

-- Public: Initialize PlayerData (idempotent).
function PlayerData:init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	startPeriodicSaveLoop()

	game:BindToClose(function()
		shuttingDown = true
		local deadline = os.clock() + persistenceConfig.BindToCloseBudgetSeconds
		local pending = 0
		for player, state in sessions do
			if state.Ready and state.CanSave and not state.IsMemoryOnly and state.Loaded then
				local snapshot = copyProfile(state.Profile)
				local key = profileKey(player)
				pending += 1
				task.spawn(function()
					saveWithRetries(snapshot, key)
					pending -= 1
				end)
			end
		end
		while (pending > 0 or leaveSavesInFlight > 0) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

-- Public: Register a callback invoked once the player's profile is ready.
function PlayerData:onProfileReady(player: Player, callback: ReadyCallback)
	local state = sessions[player]
	if state and state.Ready then
		local ok, err = pcall(callback, player, state.Profile)
		if not ok then
			warn(`[PlayerData] Profile-ready callback failed for {player.Name}: {tostring(err)}`)
		end
		return
	end
	local list = readyCallbacks[player]
	if not list then
		list = {}
		readyCallbacks[player] = list
	end
	table.insert(list, callback)
end

-- Public: Register optional cash multiplier provider to avoid circular requires.
function PlayerData:registerCashMultiplierProvider(provider: MultiplierProvider)
	cashMultiplierProvider = provider
end

function PlayerData:isReady(player: Player): boolean
	local state = sessions[player]
	return state ~= nil and state.Ready
end

function PlayerData:isMemoryOnly(player: Player): boolean
	local state = sessions[player]
	return state ~= nil and state.IsMemoryOnly
end

function PlayerData:waitForProfile(player: Player, timeoutSeconds: number?): boolean
	local timeout = timeoutSeconds or 10
	local deadline = os.clock() + timeout
	while not PlayerData:isReady(player) and os.clock() < deadline do
		if player.Parent == nil then
			break
		end
		task.wait(0.05)
	end
	return PlayerData:isReady(player)
end

function PlayerData:getProfile(player: Player): PlayerProfile?
	local state = sessions[player]
	if not state then
		return nil
	end
	return state.Profile
end

function PlayerData:getCash(player: Player): number
	local state = sessions[player]
	return if state then state.Profile.Cash else 0
end

function PlayerData:setCash(player: Player, amount: number): number
	local state = sessions[player]
	if not state then
		return 0
	end
	local value = sanitizeNumber(amount, state.Profile.Cash, 0, math.huge)
	state.Profile.Cash = value
	markDirty(state)
	ensureCashMirror(player, state.Profile)
	return value
end

--[[
  Public: Add Cash to the player's profile.
  - Applies the registered multiplier provider only for Deposit/Milestone/Settlement
    unless opts.ignoreMultiplier is true.
  - Returns the actual credited amount.
--]]
function PlayerData:addCash(player: Player, amount: number, source: string, opts: AddCashOptions?): number
	local state = sessions[player]
	if not state then
		return 0
	end
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local base = math.floor(amount)
	if base <= 0 then
		return 0
	end

	local multiplier = 1
	local ignoreMultiplier = opts ~= nil and opts.ignoreMultiplier == true
	local isMultipliableSource = source == "Deposit" or source == "Milestone" or source == "Settlement"
	if not ignoreMultiplier and isMultipliableSource and cashMultiplierProvider then
		local ok, result = pcall(cashMultiplierProvider, player, source)
		if ok and type(result) == "number" and result == result and result >= 1 then
			multiplier = result
		end
	end

	local granted = math.floor(base * multiplier)
	if granted <= 0 then
		return 0
	end
	state.Profile.Cash += granted
	markDirty(state)
	ensureCashMirror(player, state.Profile)
	return granted
end

function PlayerData:spendCash(player: Player, cost: number): boolean
	local state = sessions[player]
	if not state then
		return false
	end
	if type(cost) ~= "number" or cost ~= cost or cost < 0 then
		return false
	end
	local required = math.floor(cost)
	if state.Profile.Cash < required then
		return false
	end
	state.Profile.Cash -= required
	markDirty(state)
	ensureCashMirror(player, state.Profile)
	return true
end

function PlayerData:getBagLevel(player: Player): number
	local state = sessions[player]
	return if state then state.Profile.BagLevel else 0
end

function PlayerData:setBagLevel(player: Player, level: number): number
	local state = sessions[player]
	if not state then
		return 0
	end
	local value = sanitizeNumber(level, state.Profile.BagLevel, 0, MAX_BAG_LEVEL)
	state.Profile.BagLevel = value
	markDirty(state)
	return value
end

function PlayerData:getSpeedLevel(player: Player): number
	local state = sessions[player]
	return if state then state.Profile.SpeedLevel else 0
end

function PlayerData:setSpeedLevel(player: Player, level: number): number
	local state = sessions[player]
	if not state then
		return 0
	end
	local value = sanitizeNumber(level, state.Profile.SpeedLevel, 0, MAX_SPEED_LEVEL)
	state.Profile.SpeedLevel = value
	markDirty(state)
	return value
end

function PlayerData:getUnlockedLevel(player: Player): number
	local state = sessions[player]
	return if state then state.Profile.UnlockedLevel else levelsConfig.DefaultLevel
end

function PlayerData:setUnlockedLevel(player: Player, level: number): number
	local state = sessions[player]
	if not state then
		return levelsConfig.DefaultLevel
	end
	local value = sanitizeNumber(level, state.Profile.UnlockedLevel, 1, MAX_LEVEL)
	if value ~= state.Profile.UnlockedLevel then
		state.Profile.UnlockedLevel = value
		markDirty(state)
	end
	return value
end

function PlayerData:getBestRoundCash(player: Player, levelId: number): number
	local state = sessions[player]
	if not state then
		return 0
	end
	return state.Profile.BestRoundCash[levelId] or 0
end

-- Public: Update personal best only when cashEarned is strictly higher.
function PlayerData:updateBestRoundCash(player: Player, levelId: number, cashEarned: number): (boolean, number)
	local state = sessions[player]
	if not state then
		return false, 0
	end
	if levelId < 1 or levelId > MAX_LEVEL then
		return false, 0
	end
	if type(cashEarned) ~= "number" or cashEarned ~= cashEarned then
		return false, state.Profile.BestRoundCash[levelId] or 0
	end
	local earned = math.max(0, math.floor(cashEarned))
	local current = state.Profile.BestRoundCash[levelId] or 0
	if earned > current then
		state.Profile.BestRoundCash[levelId] = earned
		markDirty(state)
		return true, earned
	end
	return false, current
end

function PlayerData:getWinStreak(player: Player): number
	local state = sessions[player]
	return if state then state.Profile.WinStreak else 0
end

function PlayerData:setWinStreak(player: Player, streak: number): number
	local state = sessions[player]
	if not state then
		return 0
	end
	local value = sanitizeNumber(streak, state.Profile.WinStreak, 0, math.huge)
	if value ~= state.Profile.WinStreak then
		state.Profile.WinStreak = value
		markDirty(state)
	end
	return value
end

-- Public: Request an immediate async save for a player (respects serialization).
function PlayerData:savePlayer(player: Player)
	local state = sessions[player]
	if state then
		requestSave(player, state)
	end
end

return PlayerData
