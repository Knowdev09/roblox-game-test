--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)

const TitleServerService = require("../SystemPackage/TitleServerService")

type Requirement = TitleServerService.Requirement

local Module = {}

local function statAtLeast(stat: "TotalEarned" | "Rebirths")
	return function(player: Player, requirement: Requirement): boolean
		const data = DataServerService:GetData(player)
		return data ~= nil and data[stat]() >= (requirement.Amount or 0)
	end
end

function Module:Init()
	TitleServerService:RegisterRequirement("TotalEarned", statAtLeast("TotalEarned"))
	TitleServerService:RegisterRequirement("Rebirths", statAtLeast("Rebirths"))
	TitleServerService:RegisterRequirement(
		"Pass",
		function(player: Player, requirement: Requirement): boolean
			return requirement.Key ~= nil
				and MarketplaceServerService:OwnsPass(player, requirement.Key)
		end
	)
end

return Module
