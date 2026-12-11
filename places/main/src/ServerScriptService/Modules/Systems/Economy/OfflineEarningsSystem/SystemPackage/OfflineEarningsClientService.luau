--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const OfflineEarningsSharedService = require("./OfflineEarningsSharedService")

local Module = setmetatable({}, OfflineEarningsSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server to give the waiting offline earnings. Yields.
]]
function Module:CollectAsync(): boolean
	if not network then
		network = Networker.client.new("OfflineEarnings", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestCollect") == true
end

return Module
