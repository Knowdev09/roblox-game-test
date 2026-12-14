--!strict

const ManagerServerService = require("../SystemPackage/ManagerServerService")

-- PLACEHOLDER until the floor system exists and sets the real provider:
-- everyone has this many floors open, so managers can be assigned.
const OPEN_FLOORS = 3

local Module = {}

function Module:Init()
	ManagerServerService:SetFloorProvider(function(_player: Player): number
		return OPEN_FLOORS
	end)
end

return Module
