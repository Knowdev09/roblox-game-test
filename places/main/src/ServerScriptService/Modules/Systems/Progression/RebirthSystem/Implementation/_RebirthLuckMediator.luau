--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FloorBonusServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FloorBonusSystem/SystemPackage/FloorBonusServerService"
)

const RebirthConfig = require("./RebirthConfig")

local Module = {}

function Module:Init()
	FloorBonusServerService:RegisterBonus("Luck", "Rebirth", function(player: Player): number
		const data = DataServerService:GetData(player)
		return 1 + (if data then data.Rebirths() else 0) * RebirthConfig.LuckPerRebirth
	end)
end

return Module
