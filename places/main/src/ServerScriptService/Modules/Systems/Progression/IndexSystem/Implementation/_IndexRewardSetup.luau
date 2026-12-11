--!strict

const IndexServerService = require("../SystemPackage/IndexServerService")

-- PLACEHOLDER: every discovery gives the same cash until brainrots and
-- rarities exist. See the vault's Config To Ask note.
const DISCOVERY_CASH = 250

local Module = {}

function Module:Init()
	IndexServerService:SetRewardResolver(function()
		return { Kind = "Cash", Amount = DISCOVERY_CASH }
	end)
end

return Module
