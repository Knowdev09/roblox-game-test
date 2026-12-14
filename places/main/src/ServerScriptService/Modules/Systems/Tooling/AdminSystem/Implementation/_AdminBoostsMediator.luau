--!strict

const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)
const FloorBonusServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FloorBonusSystem/SystemPackage/FloorBonusServerService"
)
const ServerBoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/ServerBoostServerService"
)

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")

const SCOPE_NAMES: { [string]: string } = { Server = "this server", Global = "every server" }

type Scope = ServerBoostServerService.Scope

local Module = {}

local function readTarget(payload: { [any]: unknown }): (Scope?, string?)
	const scope, key = payload.Scope, payload.Boost
	if (scope ~= "Server" and scope ~= "Global") or typeof(key) ~= "string" then
		return nil, nil
	end
	return scope :: Scope, if AdminConfig.Boosts[key] then key else nil
end

-- Payload: Scope "Server" or "Global", Boost, Seconds. Adds time to a boost
-- that is running.
local function planStart(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const scope, key = readTarget(payload)
	const seconds = payload.Seconds
	if not scope or not key then
		return nil, "Pick a boost"
	elseif
		typeof(seconds) ~= "number"
		or not (seconds >= 1 and seconds <= AdminConfig.MaxBoostSeconds)
	then
		return nil, `Pick a time up to {AdminConfig.MaxBoostSeconds // 3600} hours`
	end
	const boost = AdminConfig.Boosts[key]
	const whole = math.floor(seconds)
	return {
		Detail = `Add {whole} s of {boost.Name} in {SCOPE_NAMES[scope]}`,
		NeedsConfirm = scope == "Global",
		RunAsync = function(): (boolean, string)
			const isDone = ServerBoostServerService:AddTimeAsync(scope :: Scope, key, whole)
			return isDone,
				if isDone then `{boost.Name} is on` else "Roblox could not save it. Try again"
		end,
	},
		nil
end

-- Payload: Scope, Boost.
local function planStop(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const scope, key = readTarget(payload)
	if not scope or not key then
		return nil, "Pick a boost"
	end
	const boost = AdminConfig.Boosts[key]
	return {
		Detail = `Stop {boost.Name} in {SCOPE_NAMES[scope]}`,
		NeedsConfirm = scope == "Global",
		RunAsync = function(): (boolean, string)
			const isDone = ServerBoostServerService:StopAsync(scope :: Scope, key)
			return isDone,
				if isDone then `{boost.Name} stopped` else "Roblox could not save it. Try again"
		end,
	},
		nil
end

function Module:Init()
	const multipliers = {}
	for key, boost in AdminConfig.Boosts do
		multipliers[key] = boost.Multiplier
	end
	ServerBoostServerService:Configure(multipliers, AdminConfig.MaxBoostSeconds)

	CashServerService:RegisterTemporaryMultiplier("ServerBoost", function()
		return ServerBoostServerService:GetMultiplier("Cash")
	end)
	FloorBonusServerService:RegisterBonus("Luck", "ServerLuck", function()
		return ServerBoostServerService:GetMultiplier("Luck")
	end)
	FloorBonusServerService:RegisterBonus("Luck", "ServerMutationLuck", function()
		return ServerBoostServerService:GetMultiplier("MutationLuck")
	end)

	AdminServerService:RegisterAction("StartBoost", planStart)
	AdminServerService:RegisterAction("StopBoost", planStop)
	AdminServerService:RegisterView("Boosts", function()
		const boosts = {}
		for key, boost in AdminConfig.Boosts do
			boosts[key] = {
				Name = boost.Name,
				Server = ServerBoostServerService:GetSecondsLeft("Server", key),
				Global = ServerBoostServerService:GetSecondsLeft("Global", key),
			}
		end
		return boosts
	end)
end

return Module
