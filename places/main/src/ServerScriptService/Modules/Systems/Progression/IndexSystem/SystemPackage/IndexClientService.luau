--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

local Module = {}

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Index", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Asks the server for one discovered entry's reward. Yields.
]]
function Module:ClaimAsync(entryKey: string): boolean
	return getNetwork():fetch("RequestClaim", entryKey) == true
end

--[[
	Asks the server for every discovered entry's reward. Returns how many. Yields.
]]
function Module:ClaimAllAsync(): number
	return getNetwork():fetch("RequestClaimAll") or 0
end

return Module
