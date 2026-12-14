--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")
const UserService = game:GetService("UserService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const MarketplaceSharedService = require("./MarketplaceSharedService")

-- Receipts kept per profile; Roblox retries a receipt for days, not forever.
const MAX_SAVED_RECEIPTS = 100
-- Roblox lets a key be written about every 6 seconds, so saves can queue.
const SAVE_TIMEOUT_SECONDS = 60
const GIFT_TARGET_COOLDOWN = 0.5
const FIND_RECEIVER_COOLDOWN = 1
const GIFT_MESSAGE = "PassGift"
-- A gift's target before the buyer picked anyone: the buyer gets it.
const NO_TARGET = 0
const OWNERSHIP_ATTEMPTS = 3
const OWNERSHIP_RETRY_SECONDS = 2

--[[
	Gives what a developer product sells. Returns false if it could not be
	given yet, and Roblox retries the purchase later.
]]
export type ProductHandler = (player: Player) -> boolean
-- What a gift product gives its receiver: a pass, or what another product
-- gives its buyer.
export type Gift = { PassKey: string } | { ProductKey: string }
-- A gift on its way. PurchaseId keeps it from being given twice.
type GiftMessage = {
	PassKey: string?,
	ProductKey: string?,
	Giver: string,
	PurchaseId: string?,
}
type FindOutcome = MarketplaceSharedService.FindOutcome
type GiftOutcome = MarketplaceSharedService.GiftOutcome
type GiftReceiver = MarketplaceSharedService.GiftReceiver

local Module = setmetatable({}, MarketplaceSharedService)

const productHandlers: { [string]: ProductHandler } = {}
-- Pass key to the bundle keys that include it (owning a bundle owns its passes).
const bundlesContaining: { [string]: { string } } = {}
-- Passes each player bought on Roblox, checked on join.
const purchasedPasses: { [Player]: { [string]: boolean } } = {}
-- What each pass gives once, the first time the player owns it.
const passRewards: { [string]: ProductHandler } = {}
-- Gift product key to what it gives.
const gifts: { [string]: Gift } = {}
-- Receipts being handled now, so a repeated callback waits its turn.
const processing: { [string]: boolean } = {}
-- The user each player last found by username, whom they may gift from afar.
const foundReceivers: { [Player]: number } = {}
local network: Networker.Server? = nil

local function ownsDirectly(player: Player, key: string): boolean
	const purchased = purchasedPasses[player]
	if purchased and purchased[key] then
		return true
	end
	const data = DataServerService:GetData(player)
	return data ~= nil and data.GiftedPasses()[key] == true
end

local function refreshPassAttributes(player: Player)
	for _, key in Module:GetPassKeys() do
		player:SetAttribute(Module.PASS_ATTRIBUTE_PREFIX .. key, Module:OwnsPass(player, key))
	end

	const data = DataServerService:GetData(player)
	if not data then
		return
	end
	for key, giveReward in passRewards do
		if
			Module:OwnsPass(player, key)
			and not data.PassRewardsGiven()[key]
			and giveReward(player)
		then
			data.PassRewardsGiven[key](true)
		end
	end
end

local function checkPurchasedPassesAsync(player: Player)
	const purchased = {}
	for _, key in Module:GetPassKeys() do
		const id = Module:GetPassId(key)
		if not id then
			continue
		end
		for attempt = 1, OWNERSHIP_ATTEMPTS do
			-- UserOwnsGamePassAsync fails when Roblox's web API is down.
			const ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
			end)
			if ok then
				purchased[key] = owns
				break
			elseif attempt < OWNERSHIP_ATTEMPTS then
				task.wait(OWNERSHIP_RETRY_SECONDS)
			end
		end
	end
	if not player:IsDescendantOf(Players) then
		return
	end
	-- A pass bought while this was checking counts, whatever the check said.
	for key, isOwned in purchasedPasses[player] or {} :: { [string]: boolean } do
		purchased[key] = purchased[key] or isOwned
	end
	purchasedPasses[player] = purchased
	DataServerService:WaitForDataAsync(player)
	refreshPassAttributes(player)
end

-- Whether anyone owns a pass, in this server or not, counting gifts they have
-- not joined to collect yet. nil when it can't be told right now.
local function userOwnsPassAsync(userId: number, key: string): boolean?
	const receiver = Players:GetPlayerByUserId(userId)
	if receiver then
		if not purchasedPasses[receiver] or not DataServerService:GetData(receiver) then
			return nil
		end
		return Module:OwnsPass(receiver, key)
	end

	const passKeys = table.clone(bundlesContaining[key] or {})
	table.insert(passKeys, key)
	const data, messages = DataServerService:ViewDataAsync(userId)
	const gifted = table.clone(data and data.GiftedPasses or {})
	for _, message in messages do
		if message.key == GIFT_MESSAGE and message.data.PassKey then
			gifted[message.data.PassKey] = true
		end
	end
	for _, passKey in passKeys do
		if gifted[passKey] then
			return true
		end
	end
	for _, passKey in passKeys do
		const id = Module:GetPassId(passKey)
		if not id then
			continue
		end
		-- UserOwnsGamePassAsync fails when Roblox's web API is down.
		const ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(userId, id)
		end)
		if not ok then
			return nil
		elseif owns then
			return true
		end
	end
	return false
end

-- Saves until the saved data passes the check: a save that was already under
-- way can finish first, without the latest change.
local function saveProfileAsync(player: Player, isSavedIn: (data: any) -> boolean): boolean
	const profile = DataServerService:GetProfile(player)
	if not profile or not profile:IsActive() then
		return false
	end
	local isSaved = false
	const connection = profile.OnAfterSave:Connect(function(savedData: any)
		isSaved = isSaved or isSavedIn(savedData)
	end)
	profile:Save()
	const started = os.clock()
	while not isSaved and profile:IsActive() and os.clock() - started < SAVE_TIMEOUT_SECONDS do
		task.wait()
	end
	connection:Disconnect()
	return isSaved
end

local function saveReceiptAsync(player: Player, purchaseId: string): boolean
	return saveProfileAsync(player, function(data: any): boolean
		return table.find(data.Receipts, purchaseId) ~= nil
	end)
end

local function rememberReceipt(player: Player, purchaseId: string)
	const data = DataServerService:GetData(player)
	if not data then
		return
	end
	data.Receipts.Insert(purchaseId)
	while #data.Receipts() > MAX_SAVED_RECEIPTS do
		data.Receipts.Remove(1)
	end
end

-- Runs a product's handler, which must not yield: the reward and the receipt
-- then change in the same moment, so one is never saved without the other.
local function grantProduct(player: Player, key: string): boolean
	const handler = productHandlers[key]
	if not handler then
		warn(`No handler for developer product {key}`)
		return false
	end
	const ok, isGranted = pcall(handler, player)
	if not ok then
		warn(`Product {key} failed: {isGranted}`)
		return false
	end
	return isGranted
end

-- Gives a gift that has arrived and tells the player who it came from. One
-- that was given before counts as given.
local function receiveGift(player: Player, gift: GiftMessage): boolean
	const data = DataServerService:GetData(player)
	if not data then
		return false
	end
	if gift.PurchaseId and table.find(data.Receipts(), gift.PurchaseId) then
		return true
	end
	local isGiven = false
	if gift.PassKey then
		isGiven = Module:GrantPass(player, gift.PassKey)
	elseif gift.ProductKey then
		isGiven = grantProduct(player, gift.ProductKey)
	end
	if not isGiven then
		return false
	end
	if gift.PurchaseId then
		rememberReceipt(player, gift.PurchaseId)
	end
	if network then
		const kind = if gift.PassKey then "Pass" else "Product"
		network:fire(player, "ReceiveGift", kind, gift.PassKey or gift.ProductKey, gift.Giver)
	end
	return true
end

-- Delivers a bought gift. Returns false to have Roblox call again later.
local function giveGiftAsync(buyer: Player, key: string, gift: Gift, purchaseId: string): boolean
	const data = DataServerService:GetData(buyer)
	if not data then
		return false
	end
	-- The purchase keeps the receiver it started with, saved, so a retry goes
	-- to the same person whoever the buyer picks next.
	local targetUserId = data.GiftPurchases()[purchaseId]
	if not targetUserId then
		targetUserId = data.GiftTargets()[key] or NO_TARGET
		const nextTarget: any = data.GiftTargets[key]
		data.GiftPurchases[purchaseId](targetUserId)
		nextTarget(nil)
		const isBound = targetUserId == NO_TARGET
			or saveProfileAsync(buyer, function(saved: any): boolean
				return saved.GiftPurchases[purchaseId] ~= nil
			end)
		if not isBound then
			return false
		end
	end

	const message: GiftMessage = {
		PassKey = (gift :: any).PassKey,
		ProductKey = (gift :: any).ProductKey,
		Giver = buyer.DisplayName,
		PurchaseId = purchaseId,
	}
	const receiver = Players:GetPlayerByUserId(targetUserId)
	local isDelivered: boolean
	if targetUserId == NO_TARGET then
		isDelivered = if message.PassKey
			then Module:GrantPass(buyer, message.PassKey)
			else grantProduct(buyer, message.ProductKey :: string)
	elseif receiver then
		isDelivered = receiveGift(receiver, message) and saveReceiptAsync(receiver, purchaseId)
	else
		isDelivered = DataServerService:SendMessageAsync(targetUserId, GIFT_MESSAGE, message)
	end
	if isDelivered then
		(data.GiftPurchases[purchaseId] :: any)(nil)
	end
	return isDelivered
end

local function processPurchaseAsync(player: Player, productId: number, purchaseId: string): boolean
	const data = DataServerService:GetData(player)
	if not data then
		return false
	end
	if not table.find(data.Receipts(), purchaseId) then
		const key = Module:GetProductKey(productId)
		if not key then
			warn(`Unknown developer product {productId}`)
			return false
		end
		const gift = gifts[key]
		const isGranted = if gift
			then giveGiftAsync(player, key, gift, purchaseId)
			else grantProduct(player, key)
		if not isGranted then
			return false
		end
		rememberReceipt(player, purchaseId)
	end
	-- The reward and the receipt must both be saved before Roblox is told
	-- the purchase is done, or a crash could lose it. A receipt found above
	-- may be from a save that failed.
	return saveReceiptAsync(player, purchaseId)
end

--[[
	Roblox's purchase callback. Roblox calls it again, on any later join, until
	it answers that the purchase was granted. Yields.
]]
function Module:ProcessReceiptAsync(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	const player = Players:GetPlayerByUserId(receipt.PlayerId)
	const purchaseId = tostring(receipt.PurchaseId)
	if not player or processing[purchaseId] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	processing[purchaseId] = true
	const ok, isDone = pcall(processPurchaseAsync, player, receipt.ProductId, purchaseId)
	processing[purchaseId] = nil
	if not ok then
		warn(`Purchase {purchaseId} failed: {isDone}`)
	end
	return if ok and isDone
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

--[[
	Sets what a developer product gives. The handler must not yield.
]]
function Module:RegisterProductHandler(key: string, handler: ProductHandler)
	productHandlers[key] = handler
end

--[[
	Sets what a pass gives once, the first time the player owns it.
]]
function Module:RegisterPassReward(passKey: string, giveReward: ProductHandler)
	passRewards[passKey] = giveReward
end

--[[
	Makes owning the bundle pass count as owning each pass in it.
]]
function Module:RegisterPassBundle(bundleKey: string, passKeys: { string })
	for _, passKey in passKeys do
		bundlesContaining[passKey] = bundlesContaining[passKey] or {}
		table.insert(bundlesContaining[passKey], bundleKey)
	end
end

--[[
	Makes a developer product a gift: the buyer picks anyone with
	RequestGiftTarget, and that user gets it, when they next join if they are
	offline. Without a target, the buyer gets it.
]]
function Module:RegisterGift(giftProductKey: string, gift: Gift)
	gifts[giftProductKey] = gift
end

function Module:OwnsPass(player: Player, key: string): boolean
	if ownsDirectly(player, key) then
		return true
	end
	for _, bundleKey in (bundlesContaining[key] or {}) :: { string } do
		if ownsDirectly(player, bundleKey) then
			return true
		end
	end
	return false
end

--[[
	Gives a pass by saving it in the player's data, as a gift does.
]]
function Module:GrantPass(player: Player, key: string): boolean
	const data = DataServerService:GetData(player)
	if not data then
		return false
	end
	data.GiftedPasses[key](true)
	refreshPassAttributes(player)
	return true
end

--[[
	Client request: finds anyone on Roblox by exact username, so this player
	can give them a gift product.
]]
function Module:RequestFindReceiver(
	player: Player,
	giftProductKey: unknown,
	username: unknown
): (FindOutcome, GiftReceiver?)
	const gift: any = if typeof(giftProductKey) == "string" then gifts[giftProductKey] else nil
	const name = if typeof(username) == "string" then Module.normalizeUsername(username) else nil
	if not gift or not name then
		return "NotFound", nil
	end
	if not RateLimit.allow(player, "FindReceiver", FIND_RECEIVER_COOLDOWN) then
		return "TryAgain", nil
	end

	-- Errors for a username nobody has, and when Roblox's web API is down.
	const isFound, result = pcall(function(): any
		return Players:GetUserIdFromNameAsync(name)
	end)
	if not isFound then
		const isUnknown = string.find(tostring(result), "Unknown user", 1, true) ~= nil
		return if isUnknown then "NotFound" else "TryAgain", nil
	end
	const userId: number = result
	if userId == player.UserId then
		return "Self", nil
	end

	-- Errors when Roblox's web API is down.
	const hasInfo, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync({ userId })
	end)
	const info = if hasInfo then infos[1] else nil
	const isOwner = if not info
		then nil
		elseif gift.PassKey then userOwnsPassAsync(userId, gift.PassKey)
		else false
	if not info or isOwner == nil or not player:IsDescendantOf(Players) then
		return "TryAgain", nil
	end

	foundReceivers[player] = userId
	return "Found",
		{
			UserId = userId,
			Name = info.Username,
			DisplayName = info.DisplayName,
			IsOwner = isOwner,
		}
end

--[[
	Client request: the next gift product this player buys goes to target, who
	is in this server or the user they last found by username.
]]
function Module:RequestGiftTarget(
	player: Player,
	giftProductKey: unknown,
	targetUserId: unknown
): GiftOutcome
	const gift: any = if typeof(giftProductKey) == "string" then gifts[giftProductKey] else nil
	if
		not gift
		or typeof(targetUserId) ~= "number"
		or not RateLimit.allow(player, "GiftTarget", GIFT_TARGET_COOLDOWN)
	then
		return "TryAgain"
	end
	if targetUserId == player.UserId then
		return "Self"
	end
	if not Players:GetPlayerByUserId(targetUserId) and foundReceivers[player] ~= targetUserId then
		return "NotFound"
	end

	-- Checked again: they may have got it since the player found them.
	const isOwner = if gift.PassKey then userOwnsPassAsync(targetUserId, gift.PassKey) else false
	const data = DataServerService:GetData(player)
	if isOwner == nil or not data then
		return "TryAgain"
	elseif isOwner then
		return "Owned"
	end
	data.GiftTargets[giftProductKey :: string](targetUserId)
	return "Ready"
end

function Module:Init()
	network = Networker.server.new(
		"Marketplace",
		Module :: any,
		{ Module.RequestFindReceiver :: any, Module.RequestGiftTarget }
	)
	MarketplaceService.ProcessReceipt = function(receipt: { [string]: any })
		return Module:ProcessReceiptAsync(receipt)
	end
end

function Module:Start()
	DataServerService:HandleMessages(
		GIFT_MESSAGE,
		function(player: Player, message: { [string]: any }): boolean
			return receiveGift(player, message :: any)
		end
	)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, wasPurchased: boolean)
			const key = Module:GetPassKey(passId)
			if not wasPurchased or not key then
				return
			end
			const purchased = purchasedPasses[player] or {}
			purchased[key] = true
			purchasedPasses[player] = purchased
			refreshPassAttributes(player)
		end
	)

	Players.PlayerAdded:Connect(checkPurchasedPassesAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPurchasedPassesAsync, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		purchasedPasses[player] = nil
		foundReceivers[player] = nil
	end)
end

return Module
