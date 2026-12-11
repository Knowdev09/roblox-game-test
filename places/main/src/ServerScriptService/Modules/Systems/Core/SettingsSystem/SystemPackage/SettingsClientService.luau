--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

local Module = {}

local network: Networker.Client? = nil

--[[
	Asks the server to save a setting. The data copy updates when it is saved.
]]
function Module:Set(key: string, value: boolean)
	if not network then
		network = Networker.client.new("Settings", Module :: any)
	end
	(network :: Networker.Client):fire("RequestSet", key, value)
end

return Module
