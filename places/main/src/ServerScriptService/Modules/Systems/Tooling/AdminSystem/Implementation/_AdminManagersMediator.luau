--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")
const AdminPlayers = require("./AdminPlayers")

const GRANT_MESSAGE = "AdminManager"

local Module = {}

-- Payload: UserId or Username, Manager, Count (1 if missing). They own it and
-- assign it themselves. Someone who is not here gets it when they next join,
-- or at once in another server.
local function plan(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const key = payload.Manager
	const count = if payload.Count == nil then 1 else payload.Count
	if typeof(key) ~= "string" or not ManagerServerService:GetManager(key) then
		return nil, "Pick a manager"
	elseif
		typeof(count) ~= "number"
		or count % 1 ~= 0
		or not (count >= 1 and count <= AdminConfig.MaxManagersPerGrant)
	then
		return nil, `Give 1 to {AdminConfig.MaxManagersPerGrant}`
	end
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	end
	return {
		Detail = `Give {count} x {key} to {target.Name} ({target.UserId})`,
		NeedsConfirm = true,
		RunAsync = function(): (boolean, string)
			const isSent = DataServerService:SendMessageAsync(
				target.UserId,
				GRANT_MESSAGE,
				{ Manager = key, Count = count }
			)
			return isSent,
				if isSent
					then `{target.Name} gets it within a minute, or when they next join`
					else "Roblox could not save it. Try again"
		end,
	},
		nil
end

function Module:Init()
	AdminServerService:RegisterAction("GiveManager", plan)
	AdminServerService:RegisterView("Managers", function()
		return ManagerServerService:GetManagers()
	end)
end

function Module:Start()
	DataServerService:HandleMessages(
		GRANT_MESSAGE,
		function(player: Player, message: { [string]: any }): boolean
			return ManagerServerService:Grant(player, message.Manager, message.Count)
		end
	)
end

return Module
