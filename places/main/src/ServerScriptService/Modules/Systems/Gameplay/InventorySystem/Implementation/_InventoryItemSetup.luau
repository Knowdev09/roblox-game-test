--!strict

--[[
	Makes the inventory's items brainrots: an item's key is the brainrot's
	entry key, and its tool carries the brainrot above the player's head.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const OverheadCarry = require("@game/ServerScriptService/Modules/Utilities/OverheadCarry")

const InventoryServerService = require("../SystemPackage/InventoryServerService")

local Module = {}

function Module:Init()
	InventoryServerService:SetItemCheck(BrainrotCatalog.hasEntry)
	InventoryServerService:SetToolBuilder(function(key: string, character: Model): (Tool?, number)
		return OverheadCarry.buildBrainrot(character, key)
	end)
end

return Module
