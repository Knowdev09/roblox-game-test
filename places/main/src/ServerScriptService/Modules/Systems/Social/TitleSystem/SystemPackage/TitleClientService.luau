--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const TitleSharedService = require("./TitleSharedService")

local Module = setmetatable({}, TitleSharedService)

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Title", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Asks the server to show an owned title. Yields.
]]
function Module:EquipAsync(key: string): boolean
	return getNetwork():fetch("RequestEquip", key) == true
end

--[[
	Tells the server the player looked at every title they own.
]]
function Module:MarkSeen()
	getNetwork():fire("RequestMarkSeen")
end

return Module
