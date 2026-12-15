--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

local Module = {}

local network: Networker.Client? = nil

--[[
	Asks the server to put the character back on its plot.
]]
function Module:GoHome()
	if not network then
		network = Networker.client.new("Plot", Module :: any)
	end
	(network :: Networker.Client):fire("RequestHome")
end

return Module
