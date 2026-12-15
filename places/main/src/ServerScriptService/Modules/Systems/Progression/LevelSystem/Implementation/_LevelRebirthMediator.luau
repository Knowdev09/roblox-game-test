--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RebirthServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthServerService"
)

const LevelServerService = require("../SystemPackage/LevelServerService")

local Module = {}

function Module:Init()
	RebirthServerService:RegisterRequirement("Level", function(player: Player): boolean
		const data = DataServerService:GetData(player)
		return data ~= nil
			and data.Level()
				>= LevelServerService.getRebirthLevel(
					data.Rebirths(),
					LevelServerService:GetSettings()
				)
	end)
end

return Module
