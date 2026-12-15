--!strict

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminPlayers = require("./AdminPlayers")

const GRANT_MESSAGE = "AdminBrainrot"

local Module = {}

-- Payload: UserId or Username, Brainrot (an entry key such as "Gold/Madudung").
-- It goes into their inventory. Someone who is not here gets it when they next
-- join, or at once in another server.
local function plan(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const key = payload.Brainrot
	if typeof(key) ~= "string" or not BrainrotCatalog.hasEntry(key) then
		return nil, "Pick a brainrot"
	end
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	end
	return {
		Detail = `Give {key} to {target.Name} ({target.UserId})`,
		NeedsConfirm = true,
		RunAsync = function(): (boolean, string)
			const isSent =
				DataServerService:SendMessageAsync(target.UserId, GRANT_MESSAGE, { Brainrot = key })
			return isSent,
				if isSent
					then `{target.Name} gets it within a minute, or when they next join`
					else "Roblox could not save it. Try again"
		end,
	},
		nil
end

function Module:Init()
	AdminServerService:RegisterAction("GiveBrainrot", plan)
end

function Module:Start()
	DataServerService:HandleMessages(
		GRANT_MESSAGE,
		function(player: Player, message: { [string]: any }): boolean
			const key = message.Brainrot
			return typeof(key) == "string" and InventoryServerService:Add(player, key)
		end
	)
end

return Module
