--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const ManagerSharedService = require("./ManagerSharedService")

local Module = setmetatable({}, ManagerSharedService)

-- Fires with the keys of managers the player just got, in the order the
-- packs gave them. What they own and where it works is in their data.
Module.Received = Signal.new()

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Manager", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Asks the server to put a manager on a floor, in place of who is there.
	Yields.
]]
function Module:AssignAsync(floor: number, key: string): boolean
	return getNetwork():fetch("RequestAssign", floor, key) == true
end

--[[
	Asks the server to take the manager off a floor. Yields.
]]
function Module:ReleaseAsync(floor: number): boolean
	return getNetwork():fetch("RequestRelease", floor) == true
end

--[[
	How many floors the player has open, counted from floor 1. Yields.
]]
function Module:GetOpenFloorsAsync(): number
	return getNetwork():fetch("RequestOpenFloors")
end

--[[
	Server message: the player got these managers.
]]
function Module:ReceiveManagers(keys: { string })
	Module.Received:Fire(keys)
end

function Module:Start()
	-- A gift can arrive before this client asks for anything. Waits for the
	-- server's remotes.
	task.spawn(getNetwork)
end

return Module
