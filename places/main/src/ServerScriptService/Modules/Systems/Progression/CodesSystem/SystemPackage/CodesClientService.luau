--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const CodesSharedService = require("./CodesSharedService")

local Module = setmetatable({}, CodesSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server to redeem a code. Yields.
]]
function Module:RedeemAsync(code: string): CodesSharedService.RedeemResult
	if not network then
		network = Networker.client.new("Codes", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestRedeem", code) or "TryAgain"
end

return Module
