--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const SET_COOLDOWN = 0.2

local Module = {}

--[[
	Client request: turn one setting on or off. Only switches in the data
	template's Settings can be set.
]]
function Module:RequestSet(player: Player, key: unknown, value: unknown): boolean
	if typeof(key) ~= "string" or typeof(value) ~= "boolean" then
		return false
	end
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "SetSetting", SET_COOLDOWN) then
		return false
	end
	if typeof(data.Settings()[key]) ~= "boolean" then
		return false
	end
	data.Settings[key](value)
	return true
end

function Module:Init()
	Networker.server.new("Settings", Module :: any, { Module.RequestSet } :: any)
end

return Module
