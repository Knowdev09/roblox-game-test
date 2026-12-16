--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const ProfileSharedService = require("./ProfileSharedService")

local Module = setmetatable({}, ProfileSharedService)

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Profile", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	The profile of a player in this server, or nil when they left or the
	server refused. Yields.
]]
function Module:FetchAsync(userId: number): ProfileSharedService.Profile?
	return getNetwork():fetch("RequestProfile", userId)
end

--[[
	Saves the local player's bio, banner color and showcase. Returns whether
	the server saved it. Yields.
]]
function Module:SaveAsync(bio: string, banner: number, showcase: { string }): boolean
	return getNetwork():fetch("RequestSave", bio, banner, showcase) == true
end

return Module
