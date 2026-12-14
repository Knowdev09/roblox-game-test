--!strict

--[[
	Who may steal what, and for which price. Roblox products have fixed
	prices, so a steal costs one of a few tiers, each its own product.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const FactorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySharedService"
)

local Module = {}
Module.__index = Module

-- PLACEHOLDERS, see the vault's Config To Ask: a brainrot worth at most this
-- many times the best one the thief's own floors make is in that tier.
-- Anything above is in the last tier.
const TIER_WORTHS = { 1, 10, 100, 1000 }
const REBIRTHS_ABOVE = 1
const PASS_REBIRTHS_ABOVE = 1

-- The product of each tier, cheapest first.
Module.Products = { "Steal1", "Steal2", "Steal3", "Steal4", "Steal5" }

--[[
	What the best brainrot of a player with this many floors is worth.
]]
function Module.getBestOwnWorth(floors: number): number
	const name = FactorySharedService.getBrainrot(floors) or ""
	return BrainrotCatalog.worth(BrainrotCatalog.entryKey("Normal", name)) or 0
end

--[[
	The product that steals a brainrot of this worth.
]]
function Module.getProduct(worth: number, bestOwnWorth: number): string
	for tier, limit in TIER_WORTHS do
		if worth <= bestOwnWorth * limit then
			return Module.Products[tier]
		end
	end
	return Module.Products[#Module.Products]
end

--[[
	Whether a player may steal from an owner with this many rebirths. The
	Higher Steals pass reaches further.
]]
function Module.canReach(ownerRebirths: number, rebirths: number, hasPass: boolean): boolean
	const above = REBIRTHS_ABOVE + (if hasPass then PASS_REBIRTHS_ABOVE else 0)
	return ownerRebirths <= rebirths + above
end

return Module
