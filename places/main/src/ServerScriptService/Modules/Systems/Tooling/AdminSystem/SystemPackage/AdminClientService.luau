--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const AdminTypes = require("./AdminTypes")

export type Result = AdminTypes.Result

local Module = {}

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("Admin", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	Asks the server for an admin action. nil means this player is no admin.
	Yields.
]]
function Module:RequestAsync(name: string, payload: { [string]: any }): Result?
	return getNetwork():fetch("RequestAction", name, payload)
end

--[[
	Says yes to a "Confirm" result, with what the admin typed if it has a
	Phrase. Yields.
]]
function Module:ConfirmAsync(token: string, typed: string?): Result?
	return getNetwork():fetch("RequestConfirm", token, typed)
end

--[[
	Asks for something the panel shows: "Access", "Players", "PlayerData",
	"Managers", "Boosts", "Events" or "Bans". nil when refused. Yields.
]]
function Module:ViewAsync(name: string, payload: { [string]: any }): any
	return getNetwork():fetch("RequestView", name, payload)
end

return Module
