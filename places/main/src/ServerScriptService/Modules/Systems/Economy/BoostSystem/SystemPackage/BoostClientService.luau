--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

local Module = {}

-- Keep in sync with ServerBoostServerService.AttributePrefix.
const SERVER_BOOST_PREFIX = "ServerBoost_"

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

--[[
	When (os.time) each boost an admin started for this server or every server
	ends, by boost key.
]]
function Module:GetServerBoostEnds(): { [string]: number }
	const ends = {}
	for name, value in workspace:GetAttributes() do
		if
			string.sub(name, 1, #SERVER_BOOST_PREFIX) == SERVER_BOOST_PREFIX
			and typeof(value) == "number"
		then
			ends[string.sub(name, #SERVER_BOOST_PREFIX + 1)] = value
		end
	end
	return ends
end

return Module
