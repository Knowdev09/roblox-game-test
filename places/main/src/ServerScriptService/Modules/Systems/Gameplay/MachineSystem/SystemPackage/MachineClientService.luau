--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const MachineSharedService = require("./MachineSharedService")

local Module = setmetatable({}, MachineSharedService)

-- Each fires when the player got something: the number of a wheel prize; the
-- entry key of a capsule's brainrot and whether the player never had it.
Module.PrizeWon = Signal.new()
Module.CapsuleOpened = Signal.new()

local network: Networker.Client? = nil

local function requestAsync(name: string, ...: any): (string?, any, any)
	if not network then
		return "Try again", nil, nil
	end
	return network:fetch(name, ...)
end

--[[
	Tries to mutate the brainrot in the player's hand. Returns what stopped it,
	or nil and the brainrot's key afterward. Yields.
]]
function Module:MutateAsync(key: string): (string?, string?)
	const problem, result = requestAsync("RequestMutate", key)
	return problem, result
end

--[[
	Uses the free spin. Returns what stopped it. Yields.
]]
function Module:SpinAsync(): string?
	const problem, index = requestAsync("RequestSpin")
	if index then
		Module.PrizeWon:Fire(index)
	end
	return problem
end

--[[
	Opens a capsule for cash. Returns what stopped it. Yields.
]]
function Module:OpenCapsuleAsync(): string?
	const problem, key, isNew = requestAsync("RequestOpenCapsule")
	if key then
		Module.CapsuleOpened:Fire(key, isNew)
	end
	return problem
end

--[[
	Called by the server.
]]
function Module:ReceivePrize(index: number)
	Module.PrizeWon:Fire(index)
end

--[[
	Called by the server.
]]
function Module:ReceiveCapsule(key: string, isNew: boolean)
	Module.CapsuleOpened:Fire(key, isNew)
end

function Module:Init()
	network = Networker.client.new("Machine", Module :: any)
end

return Module
