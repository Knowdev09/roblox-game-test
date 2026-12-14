--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const StealSharedService = require("./StealSharedService")

local Module = setmetatable({}, StealSharedService)

-- Fires with the thief's name and the entry key of a brainrot they took.
Module.Robbed = Signal.new()

local network: Networker.Client? = nil

--[[
	Asks to steal a brainrot. Returns what stopped it, or nil and the product
	to buy. Yields.
]]
function Module:RequestAsync(plotId: number, itemId: number): (string?, string?)
	if not network then
		return "Try again", nil
	end
	return network:fetch("RequestSteal", plotId, itemId)
end

--[[
	Called by the server.
]]
function Module:ReceiveTheft(thief: string, key: string)
	Module.Robbed:Fire(thief, key)
end

function Module:Init()
	network = Networker.client.new("Steal", Module :: any)
end

return Module
