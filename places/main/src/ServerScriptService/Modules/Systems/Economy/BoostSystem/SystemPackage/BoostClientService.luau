--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

local Module = {}

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Boost", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Drinks one of this player's stored potions. Returns false when the
	server refused it (none left, or asked too fast).
]]
function Module:UsePotionAsync(key: string): boolean
	return getNetwork():fetch("UsePotion", key) == true
end

return Module
