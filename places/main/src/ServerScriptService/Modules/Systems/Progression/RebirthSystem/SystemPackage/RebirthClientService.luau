--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const RebirthSharedService = require("./RebirthSharedService")

local Module = setmetatable({}, RebirthSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server to rebirth. Yields.
]]
function Module:RebirthAsync(): boolean
	if not network then
		network = Networker.client.new("Rebirth", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestRebirth") == true
end

return Module
