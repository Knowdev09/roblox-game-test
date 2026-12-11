--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const GroupRewardSharedService = require("./GroupRewardSharedService")

local Module = setmetatable({}, GroupRewardSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server for the group reward. Yields.
]]
function Module:ClaimAsync(): GroupRewardSharedService.ClaimResult
	if not network then
		network = Networker.client.new("GroupReward", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestClaim") or "TryAgain"
end

return Module
