--!strict

const FloorBonusServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FloorBonusSystem/SystemPackage/FloorBonusServerService"
)

const ManagerServerService = require("../SystemPackage/ManagerServerService")

local Module = {}

function Module:Init()
	for _, kind in { "Speed", "Luck", "Value" } :: { FloorBonusServerService.Kind } do
		FloorBonusServerService:RegisterBonus(
			kind :: FloorBonusServerService.Kind,
			"Manager",
			function(player: Player, floor: number): number
				return ManagerServerService:GetMultiplier(
					player,
					floor,
					kind :: FloorBonusServerService.Kind
				)
			end
		)
	end
end

return Module
