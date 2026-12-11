--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const MarketplaceSharedService = require("./MarketplaceSharedService")

local Module = setmetatable({}, MarketplaceSharedService)

local network: Networker.Client? = nil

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
	Buys a gift product for another player in the server.
]]
function Module:PromptGiftAsync(giftProductKey: string, receiver: Player): boolean
	if not getNetwork():fetch("RequestGiftTarget", receiver.UserId) then
		return false
	end
	return Module:PromptProduct(giftProductKey)
end

--[[
	Whether this player owns the pass, gifts and bundles included, as the
	server last said.
]]
function Module:OwnsPass(key: string): boolean
	return Players.LocalPlayer:GetAttribute(Module.PASS_ATTRIBUTE_PREFIX .. key) == true
end

return Module
