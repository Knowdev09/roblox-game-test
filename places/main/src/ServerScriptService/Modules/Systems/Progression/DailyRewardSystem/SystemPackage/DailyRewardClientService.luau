--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DailyRewardSharedService = require("./DailyRewardSharedService")

local Module = setmetatable({}, DailyRewardSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server for today's reward. Returns the day claimed, or nil. Yields.
]]
function Module:ClaimAsync(): number?
	if not network then
		network = Networker.client.new("DailyReward", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestClaim")
end

return Module
