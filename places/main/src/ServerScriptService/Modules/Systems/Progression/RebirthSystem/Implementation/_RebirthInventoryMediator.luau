--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)

const RebirthServerService = require("../SystemPackage/RebirthServerService")

const RebirthBrainrots = require("./RebirthBrainrots")
const RebirthConfig = require("./RebirthConfig")

local Module = {}

local function pick(player: Player): { [string]: number }?
	const data = DataServerService:GetData(player)
	return if data
		then RebirthBrainrots.pick(
			data.Inventory.Stacks(),
			data.Inventory.Favorites(),
			RebirthConfig.BrainrotMutation,
			RebirthConfig.BrainrotCount
		)
		else nil
end

function Module:Init()
	RebirthServerService:RegisterRequirement("Brainrots", function(player: Player): boolean
		return pick(player) ~= nil
	end)
	RebirthServerService:RegisterPayment("Brainrots", function(player: Player)
		for key, count in pick(player) or {} :: { [string]: number } do
			InventoryServerService:Remove(player, key, count)
		end
	end)
end

return Module
