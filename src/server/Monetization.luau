--!strict
-- Monetization.luau: server-authoritative gamepass ownership cache, product
-- purchase gating, idempotent ProcessReceipt ledger, and fixed-value grants.

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local serverRoot = script:FindFirstAncestor("Server") :: Instance
local Remotes = require(serverRoot:WaitForChild("Remotes"))
local PlayerData = require(serverRoot:WaitForChild("PlayerData"))
local ShiftController = require(serverRoot:WaitForChild("ShiftController"))
local CoreSpawner = require(serverRoot:WaitForChild("CoreSpawner"))

local monetizationConfig = GameConfig.Monetization
local persistenceConfig = GameConfig.Persistence
local shiftConfig = GameConfig.Shift

type PassCacheEntry = { value: boolean, checkedAt: number }
type OwnershipCallback = (Player, string) -> ()
type PurchaseResult = { allowed: boolean, productId: number, message: string }

local Monetization = {}

local initialized: boolean = false
local passCache: { [Player]: { [string]: PassCacheEntry } } = {}
local ownershipCallbacks: { OwnershipCallback } = {}
local productRequestTimes: { [Player]: number } = {}
local shieldChargesByPlayer: { [Player]: number } = {}
local reviveArmedRoundByPlayer: { [Player]: number } = {}
local reviveClaimedRoundByPlayer: { [Player]: number } = {}
local processedReceipts: { [string]: boolean } = {}
local inMemoryProcessing: { [string]: boolean } = {}
local receiptStore: DataStore? = nil
local receiptStoreChecked: boolean = false
local rainToken: number = 0
local connections: { RBXScriptConnection } = {}

local gamepassList = {
	{ Key = "DoubleCash", Def = monetizationConfig.Gamepasses.DoubleCash },
	{ Key = "ExtraBag", Def = monetizationConfig.Gamepasses.ExtraBag },
}

local productList = {
	{ Key = "ExtraTime", Def = monetizationConfig.Products.ExtraTime },
	{ Key = "InstantCash", Def = monetizationConfig.Products.InstantCash },
	{ Key = "EpicCoreRain", Def = monetizationConfig.Products.EpicCoreRain },
	{ Key = "InstantRevive", Def = monetizationConfig.Products.InstantRevive },
	{ Key = "LaserShield", Def = monetizationConfig.Products.LaserShield },
}

local function getPassDef(passKey: string): any
	for _, entry in gamepassList do
		if entry.Key == passKey then
			return entry.Def
		end
	end
	return nil
end

local function findProductByKey(productKey: string): (string?, any)
	local keys = monetizationConfig.ProductKeys
	if productKey == keys.ExtraTime then
		return "ExtraTime", monetizationConfig.Products.ExtraTime
	elseif productKey == keys.InstantCash then
		return "InstantCash", monetizationConfig.Products.InstantCash
	elseif productKey == keys.EpicCoreRain then
		return "EpicCoreRain", monetizationConfig.Products.EpicCoreRain
	elseif productKey == keys.InstantRevive then
		return "InstantRevive", monetizationConfig.Products.InstantRevive
	elseif productKey == keys.LaserShield then
		return "LaserShield", monetizationConfig.Products.LaserShield
	end
	return nil, nil
end

local function findProductById(productId: number): (string?, any)
	for _, entry in productList do
		if entry.Def.Id ~= 0 and entry.Def.Id == productId then
			return entry.Key, entry.Def
		end
	end
	return nil, nil
end

local function getReceiptStore(): DataStore?
	if receiptStoreChecked then
		return receiptStore
	end
	receiptStoreChecked = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(persistenceConfig.ReceiptStoreName)
	end)
	if ok and result then
		receiptStore = result :: DataStore
	else
		warn(`[Monetization] Receipt ledger unavailable; using in-memory idempotency.`)
		receiptStore = nil
	end
	return receiptStore
end

local function notifyOwnershipChanged(player: Player, passKey: string)
	for _, callback in ownershipCallbacks do
		local ok, err = pcall(callback, player, passKey)
		if not ok then
			warn(`[Monetization] Ownership callback failed: {tostring(err)}`)
		end
	end
end

local function refreshPass(player: Player, passKey: string, knownValue: boolean?)
	if player.Parent == nil then
		return
	end
	local def = getPassDef(passKey)
	if not def or type(def.Id) ~= "number" or def.Id == 0 then
		return
	end
	local playerCache = passCache[player]
	if not playerCache then
		playerCache = {}
		passCache[player] = playerCache
	end
	if knownValue ~= nil then
		playerCache[passKey] = { value = knownValue, checkedAt = os.clock() }
		notifyOwnershipChanged(player, passKey)
		return
	end
	playerCache[passKey] = nil
	Monetization:hasPass(player, passKey)
	notifyOwnershipChanged(player, passKey)
end

-- Public: Register a callback invoked when gamepass ownership may have changed.
function Monetization:registerOwnershipChangedCallback(callback: OwnershipCallback)
	table.insert(ownershipCallbacks, callback)
end

-- Public: Cached gamepass ownership check; returns false for ID 0 or on failure.
function Monetization:hasPass(player: Player, passKey: string): boolean
	local def = getPassDef(passKey)
	if not def or type(def.Id) ~= "number" or def.Id == 0 then
		return false
	end
	local playerCache = passCache[player]
	if not playerCache then
		playerCache = {}
		passCache[player] = playerCache
	end
	local now = os.clock()
	local entry = playerCache[passKey]
	if entry and (now - entry.checkedAt) < monetizationConfig.OwnershipCacheSeconds then
		return entry.value
	end

	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, def.Id)
	end)
	if not ok then
		warn(`[Monetization] Gamepass ownership check failed for {player.Name}: {tostring(result)}`)
		local failureAge = monetizationConfig.OwnershipCacheSeconds
			- monetizationConfig.OwnershipFailureRetrySeconds
		if failureAge < 0 then
			failureAge = 0
		end
		playerCache[passKey] = { value = false, checkedAt = now - failureAge }
		return false
	end

	local owned = result == true
	playerCache[passKey] = { value = owned, checkedAt = now }
	return owned
end

-- Public: Cash multiplier from owned gamepasses for eligible sources.
function Monetization:getCashMultiplier(player: Player, source: string): number
	if source ~= "Deposit" and source ~= "Milestone" and source ~= "Settlement" then
		return 1
	end
	if Monetization:hasPass(player, "DoubleCash") then
		local mult = monetizationConfig.Gamepasses.DoubleCash.CashMultiplier
		if type(mult) == "number" and mult >= 1 then
			return mult
		end
	end
	return 1
end

-- Public: Extra bag slots from the Extra Bag gamepass.
function Monetization:getExtraBagSlots(player: Player): number
	if Monetization:hasPass(player, "ExtraBag") then
		local slots = monetizationConfig.Gamepasses.ExtraBag.BonusSlots
		if type(slots) == "number" and slots > 0 then
			return math.floor(slots)
		end
	end
	return 0
end

-- Public: Server-gated product purchase request from the client.
function Monetization:requestProductPurchase(player: Player, productKey: any): PurchaseResult
	local result: PurchaseResult = {
		allowed = false,
		productId = 0,
		message = monetizationConfig.NoIdLabel,
	}
	if type(productKey) ~= "string" then
		return result
	end
	local key, def = findProductByKey(productKey)
	if not key or not def or type(def.Id) ~= "number" or def.Id == 0 then
		return result
	end
	result.productId = def.Id

	local now = os.clock()
	local last = productRequestTimes[player]
	if last and now - last < monetizationConfig.RequestRateLimitSeconds then
		result.message = monetizationConfig.OfferUnavailableMessage
		return result
	end
	productRequestTimes[player] = now

	if key == "ExtraTime" then
		local window = def.OfferWindowSeconds
		local active = ShiftController:getPhase() == shiftConfig.ActivePhase
		local remaining = ShiftController:getRemaining()
		if not active or type(window) ~= "number" or remaining > window then
			result.message = monetizationConfig.OfferUnavailableMessage
			return result
		end
	elseif key == "InstantRevive" then
		local targetRound = ShiftController:getRoundId()
		if ShiftController:getPhase() ~= shiftConfig.ActivePhase then
			targetRound += 1
		end
		if reviveClaimedRoundByPlayer[player] == targetRound then
			result.message = monetizationConfig.OfferUnavailableMessage
			return result
		end
	end

	result.allowed = true
	result.message = ""
	return result
end

local function claimReceipt(store: DataStore, ledgerKey: string): string
	local maxAttempts = monetizationConfig.MaxReceiptAttempts
	for attempt = 1, maxAttempts do
		local outcome: string = "Error"
		local ok, err = pcall(function()
			store:UpdateAsync(ledgerKey, function(oldValue: any)
				if type(oldValue) == "table" then
					local record = oldValue :: { [string]: any }
					if record.State == "Granted" then
						outcome = "AlreadyGranted"
						return nil
					end
					if record.State == "Processing" then
						local updatedAt = record.UpdatedAt
						if type(updatedAt) == "number"
							and (os.time() - updatedAt) < persistenceConfig.ReceiptClaimTimeoutSeconds
						then
							outcome = "InProgress"
							return nil
						end
					end
				end
				outcome = "Claimed"
				return { State = "Processing", UpdatedAt = os.time() }
			end)
		end)
		if ok then
			return outcome
		end
		warn(`[Monetization] Receipt claim attempt {attempt} failed: {tostring(err)}`)
		if attempt < maxAttempts then
			task.wait(
				persistenceConfig.BaseRetrySeconds
					* persistenceConfig.BackoffMultiplier ^ (attempt - 1)
			)
		end
	end
	return "Error"
end

local function markReceiptGranted(store: DataStore, ledgerKey: string): boolean
	local maxAttempts = monetizationConfig.MaxReceiptAttempts
	for attempt = 1, maxAttempts do
		local ok, err = pcall(function()
			store:UpdateAsync(ledgerKey, function(_oldValue: any)
				return { State = "Granted", UpdatedAt = os.time() }
			end)
		end)
		if ok then
			return true
		end
		warn(`[Monetization] Receipt grant-mark attempt {attempt} failed: {tostring(err)}`)
		if attempt < maxAttempts then
			task.wait(
				persistenceConfig.BaseRetrySeconds
					* persistenceConfig.BackoffMultiplier ^ (attempt - 1)
			)
		end
	end
	return false
end

local function sendProductNotify(player: Player, text: string, kind: string?)
	local event = Remotes:getEvent("Notify")
	if event then
		event:FireClient(player, { kind = kind or "Product", text = text })
	end
end

local function broadcastRainStart(def: any)
	local duration = def.DurationSeconds
	if type(duration) ~= "number" or duration <= 0 then
		duration = 30
	end
	local rarity = if type(def.Rarity) == "string" then def.Rarity else "Epic"
	local maxCores = if type(def.MaxActiveCores) == "number" then def.MaxActiveCores else 12

	rainToken += 1
	local token = rainToken

	local announcement = Remotes:getEvent("Announcement")
	if announcement then
		announcement:FireAllClients({
			kind = "EpicRain",
			text = monetizationConfig.EpicRainAnnouncement,
		})
	end
	local rainState = Remotes:getEvent("CoreRainState")
	if rainState then
		rainState:FireAllClients({
			active = true,
			remaining = duration,
			duration = duration,
			rarity = rarity,
			maxActiveCores = maxCores,
		})
	end

	task.delay(duration, function()
		if token ~= rainToken then
			return
		end
		local stateEvent = Remotes:getEvent("CoreRainState")
		if stateEvent then
			stateEvent:FireAllClients({
				active = false,
				remaining = 0,
				duration = duration,
				rarity = rarity,
				maxActiveCores = maxCores,
			})
		end
	end)
end

local function grantProduct(key: string, def: any, receiptInfo: any): boolean
	local playerId = receiptInfo.PlayerId
	local player = if type(playerId) == "number" then Players:GetPlayerByUserId(playerId) else nil

	if key == "ExtraTime" then
		if not player then
			warn(`[Monetization] ExtraTime receipt for missing player {tostring(playerId)}; retrying later.`)
			return false
		end
		local window = def.OfferWindowSeconds
		local seconds = def.Seconds
		if type(seconds) ~= "number" or seconds <= 0 then
			seconds = 15
		end
		local active = ShiftController:getPhase() == shiftConfig.ActivePhase
		local remaining = ShiftController:getRemaining()
		if not active or type(window) ~= "number" or remaining > window then
			warn(`[Monetization] ExtraTime receipt outside valid window for {player.Name}; consuming without time.`)
			sendProductNotify(player, monetizationConfig.OfferUnavailableMessage)
			return true
		end
		local extended = ShiftController:extendTime(seconds)
		if not extended then
			warn(`[Monetization] ExtraTime extension rejected for {player.Name}; consuming receipt.`)
			sendProductNotify(player, monetizationConfig.OfferUnavailableMessage)
			return true
		end
		sendProductNotify(player, string.format(monetizationConfig.PurchaseSuccessFormat, def.Name), "Purchase")
		return true
	end

	if key == "InstantCash" then
		if not player then
			warn(`[Monetization] InstantCash receipt for missing player {tostring(playerId)}; retrying later.`)
			return false
		end
		if not PlayerData:isReady(player) then
			PlayerData:waitForProfile(player, 5)
		end
		if player.Parent == nil or not PlayerData:isReady(player) then
			warn(`[Monetization] InstantCash profile not ready for {player.Name}; retrying later.`)
			return false
		end
		local cash = def.Cash
		if type(cash) ~= "number" or cash <= 0 then
			cash = 1000
		end
		local credited = PlayerData:addCash(player, cash, "InstantCash", { ignoreMultiplier = true })
		if credited <= 0 then
			return false
		end
		sendProductNotify(player, string.format(monetizationConfig.PurchaseSuccessFormat, def.Name), "Purchase")
		return true
	end

	if key == "EpicCoreRain" then
		local ok, started = pcall(function()
			return CoreSpawner:startEpicRain(def)
		end)
		if not ok or not started then
			warn(`[Monetization] EpicCoreRain failed to start: {tostring(started)}`)
			return false
		end
		broadcastRainStart(def)
		return true
	end

	if key == "InstantRevive" then
		if not player then
			warn(`[Monetization] InstantRevive receipt for missing player {tostring(playerId)}; retrying later.`)
			return false
		end
		-- Purchases made in Lobby/Summary arm the upcoming round; once per round.
		local roundId = ShiftController:getRoundId()
		if ShiftController:getPhase() ~= shiftConfig.ActivePhase then
			roundId += 1
		end
		if reviveClaimedRoundByPlayer[player] == roundId then
			-- Once per round: already armed/used this round.
			sendProductNotify(player, monetizationConfig.OfferUnavailableMessage)
			return true
		end
		local reviveCount = def.ReviveCount
		if type(reviveCount) ~= "number" or reviveCount < 1 then
			reviveCount = 1
		end
		reviveClaimedRoundByPlayer[player] = roundId
		reviveArmedRoundByPlayer[player] = roundId
		sendProductNotify(player, string.format(monetizationConfig.PurchaseSuccessFormat, def.Name), "Purchase")
		return true
	end

	if key == "LaserShield" then
		if not player then
			warn(`[Monetization] LaserShield receipt for missing player {tostring(playerId)}; retrying later.`)
			return false
		end
		local shieldHits = def.ShieldHits
		if type(shieldHits) ~= "number" or shieldHits < 1 then
			shieldHits = 1
		end
		shieldChargesByPlayer[player] = (shieldChargesByPlayer[player] or 0) + math.floor(shieldHits)
		sendProductNotify(player, string.format(monetizationConfig.PurchaseSuccessFormat, def.Name), "Purchase")
		return true
	end

	return false
end

local function onProcessReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	if type(receiptInfo) ~= "table" then
		warn(`[Monetization] Malformed receipt info; consuming without grant.`)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local purchaseId = receiptInfo.PurchaseId
	local productId = receiptInfo.ProductId
	local playerId = receiptInfo.PlayerId
	if type(purchaseId) ~= "string"
		or purchaseId == ""
		or type(productId) ~= "number"
		or type(playerId) ~= "number"
	then
		warn(`[Monetization] Invalid receipt fields; consuming without grant.`)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local key, def = findProductById(productId)
	if not key or not def or def.Id == 0 then
		warn(`[Monetization] Unknown/unconfigured product {tostring(productId)}; consuming receipt without grant.`)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if processedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local store = getReceiptStore()
	if not store then
		if inMemoryProcessing[purchaseId] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		inMemoryProcessing[purchaseId] = true
		local ok, granted = pcall(grantProduct, key, def, receiptInfo)
		inMemoryProcessing[purchaseId] = nil
		if ok and granted then
			processedReceipts[purchaseId] = true
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		warn(`[Monetization] In-memory receipt grant failed for {purchaseId}: {tostring(granted)}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ledgerKey = persistenceConfig.ReceiptKeyPrefix .. purchaseId
	local claim = claimReceipt(store, ledgerKey)
	if claim == "AlreadyGranted" then
		processedReceipts[purchaseId] = true
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if claim ~= "Claimed" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ok, granted = pcall(grantProduct, key, def, receiptInfo)
	if not ok or not granted then
		warn(`[Monetization] Receipt grant failed for {purchaseId}: {tostring(granted)}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	processedReceipts[purchaseId] = true
	local marked = markReceiptGranted(store, ledgerKey)
	if not marked then
		warn(`[Monetization] Grant succeeded but ledger mark failed for {purchaseId}; keeping in-memory guard.`)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Public: Initialize Monetization (idempotent).
function Monetization:init()
	if initialized then
		return
	end
	initialized = true

	PlayerData:registerCashMultiplierProvider(function(player: Player, source: string)
		return Monetization:getCashMultiplier(player, source)
	end)

	local requestFunction = Remotes:getFunction("RequestProductPurchase")
	if requestFunction then
		requestFunction.OnServerInvoke = function(player: Player, productKey: any)
			return Monetization:requestProductPurchase(player, productKey)
		end
	end

	MarketplaceService.ProcessReceipt = onProcessReceipt

	table.insert(
		connections,
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(
			player: Player,
			gamePassId: number,
			wasPurchased: boolean
		)
			for _, entry in gamepassList do
				local def = entry.Def
				if type(def.Id) == "number" and def.Id ~= 0 and def.Id == gamePassId then
					if wasPurchased then
						refreshPass(player, entry.Key, true)
					else
						refreshPass(player, entry.Key, nil)
					end
					break
				end
			end
		end)
	)

	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			task.spawn(function()
				for _, entry in gamepassList do
					local def = entry.Def
					if type(def.Id) == "number" and def.Id ~= 0 then
						Monetization:hasPass(player, entry.Key)
						notifyOwnershipChanged(player, entry.Key)
					end
				end
			end)
		end)
	)

	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			passCache[player] = nil
			productRequestTimes[player] = nil
			shieldChargesByPlayer[player] = nil
			reviveArmedRoundByPlayer[player] = nil
			reviveClaimedRoundByPlayer[player] = nil
		end)
	)

	for _, player in Players:GetPlayers() do
		task.spawn(function()
			for _, entry in gamepassList do
				local def = entry.Def
				if type(def.Id) == "number" and def.Id ~= 0 then
					Monetization:hasPass(player, entry.Key)
					notifyOwnershipChanged(player, entry.Key)
				end
			end
		end)
	end
end

-- Public: Consume one charged Laser Shield hit; returns true when absorbed.
function Monetization:consumeLaserShield(player: Player): boolean
	local charges = shieldChargesByPlayer[player]
	if not charges or charges <= 0 then
		return false
	end
	charges -= 1
	if charges > 0 then
		shieldChargesByPlayer[player] = charges
	else
		shieldChargesByPlayer[player] = nil
	end
	return true
end

-- Public: Consume an armed Instant Revive for the current round (once per round).
function Monetization:consumeInstantRevive(player: Player): boolean
	local armedRound = reviveArmedRoundByPlayer[player]
	if armedRound == nil then
		return false
	end
	if armedRound ~= ShiftController:getRoundId() then
		reviveArmedRoundByPlayer[player] = nil
		return false
	end
	if not ShiftController:isHazardActive() then
		return false
	end
	reviveArmedRoundByPlayer[player] = nil
	return true
end

-- Public: Force a refresh for a player's gamepass ownership (used by ownership hooks).
function Monetization:refreshPlayerPasses(player: Player)
	for _, entry in gamepassList do
		local def = entry.Def
		if type(def.Id) == "number" and def.Id ~= 0 then
			refreshPass(player, entry.Key, nil)
		end
	end
end

return Monetization
