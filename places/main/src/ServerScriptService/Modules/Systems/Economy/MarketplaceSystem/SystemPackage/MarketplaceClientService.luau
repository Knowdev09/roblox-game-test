--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const MarketplaceSharedService = require("./MarketplaceSharedService")

export type FindOutcome = MarketplaceSharedService.FindOutcome
export type GiftOutcome = MarketplaceSharedService.GiftOutcome
export type GiftReceiver = MarketplaceSharedService.GiftReceiver
export type ProductInfo = {
	Name: string,
	-- An image id, or nil when the item has no icon.
	Icon: string?,
	Price: number?,
}

local Module = setmetatable({}, MarketplaceSharedService)

-- Fires with "Pass" or "Product", its key and the giver's name when another
-- player's gift arrives. Connect during Init: a gift can be waiting when the player joins.
Module.GiftReceived = Signal.new()

local network: Networker.Client? = nil
const infos: { [string]: ProductInfo } = {}

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Marketplace", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Opens Roblox's purchase prompt for a pass. Returns false if the pass has
	no id yet.
]]
function Module:PromptPass(key: string): boolean
	const id = Module:GetPassId(key)
	if not id then
		warn(`Pass {key} is not set up yet`)
		return false
	end
	MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
	return true
end

--[[
	Opens Roblox's purchase prompt for a developer product. Returns false if
	the product has no id yet.
]]
function Module:PromptProduct(key: string): boolean
	const id = Module:GetProductId(key)
	if not id then
		warn(`Product {key} is not set up yet`)
		return false
	end
	MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
	return true
end

--[[
	A pass's or product's name, icon and Robux price as Roblox lists them, or
	nil when it isn't set up or Roblox can't be reached. Remembered once known.
]]
function Module:GetInfoAsync(kind: "Pass" | "Product", key: string): ProductInfo?
	const cacheKey = `{kind}:{key}`
	if infos[cacheKey] then
		return infos[cacheKey]
	end
	const id = if kind == "Pass" then Module:GetPassId(key) else Module:GetProductId(key)
	if not id then
		return nil
	end
	-- GetProductInfo errors when Roblox's web API is down or throttled.
	const ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(
			id,
			if kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
		)
	end)
	if not ok or not info then
		return nil
	end
	const iconId = info.IconImageAssetId
	const result: ProductInfo = {
		Name = info.Name,
		Icon = if iconId and iconId ~= 0 then `rbxassetid://{iconId}` else nil,
		Price = info.PriceInRobux,
	}
	infos[cacheKey] = result
	return result
end

--[[
	The Robux price of a pass or product, or nil when it isn't set up, isn't
	for sale, or Roblox can't be reached.
]]
function Module:GetPriceAsync(kind: "Pass" | "Product", key: string): number?
	const info = Module:GetInfoAsync(kind, key)
	return if info then info.Price else nil
end

--[[
	Finds anyone on Roblox by exact username, to give them a gift product.
	The receiver comes only with "Found". Yields.
]]
function Module:FindReceiverAsync(
	giftProductKey: string,
	username: string
): (FindOutcome, GiftReceiver?)
	return getNetwork():fetch("RequestFindReceiver", giftProductKey, username)
end

--[[
	Opens the purchase prompt of a gift product for a player in this server or
	the one FindReceiverAsync last found. "Ready" means it opened. Yields.
]]
function Module:PromptGiftAsync(giftProductKey: string, receiverUserId: number): GiftOutcome
	const outcome: GiftOutcome =
		getNetwork():fetch("RequestGiftTarget", giftProductKey, receiverUserId)
	if outcome == "Ready" and not Module:PromptProduct(giftProductKey) then
		return "TryAgain"
	end
	return outcome
end

--[[
	Server message: another player gave this one a pass or a product.
]]
function Module:ReceiveGift(kind: "Pass" | "Product", key: string, giver: string)
	Module.GiftReceived:Fire(kind, key, giver)
end

function Module:Start()
	-- The server can send a gift before this client asks for anything. Waits
	-- for the server's remotes.
	task.spawn(getNetwork)
end

--[[
	Whether this player owns the pass, gifts and bundles included, as the
	server last said.
]]
function Module:OwnsPass(key: string): boolean
	return Players.LocalPlayer:GetAttribute(Module.PASS_ATTRIBUTE_PREFIX .. key) == true
end

return Module
