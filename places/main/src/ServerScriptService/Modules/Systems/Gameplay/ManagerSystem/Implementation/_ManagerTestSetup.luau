--!strict

--[[
	Studio only, until the floor system exists and sets the real provider:
	every player has this many floors open, so managers can be tested.
]]

const RunService = game:GetService("RunService")

const ManagerServerService = require("../SystemPackage/ManagerServerService")

const OPEN_FLOORS = 3

local Module = {}

function Module:Init()
	if RunService:IsStudio() then
		ManagerServerService:SetFloorProvider(function(_player: Player): number
			return OPEN_FLOORS
		end)
	end
end

return Module
