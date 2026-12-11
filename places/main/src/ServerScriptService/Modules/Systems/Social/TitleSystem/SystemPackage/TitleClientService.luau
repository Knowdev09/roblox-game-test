--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const TitleSharedService = require("./TitleSharedService")

local Module = setmetatable({}, TitleSharedService)

local network: Networker.Client? = nil

--[[
	Asks the server to show an owned title. Yields.
]]
function Module:EquipAsync(key: string): boolean
	if not network then
		network = Networker.client.new("Title", Module :: any)
	end
	return (network :: Networker.Client):fetch("RequestEquip", key) == true
end

return Module
