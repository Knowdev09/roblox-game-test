--!strict

const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)

const FactoryServerService = require("../SystemPackage/FactoryServerService")

local Module = {}

function Module:Init()
	ManagerServerService:SetFloorProvider(function(player: Player): number
		return FactoryServerService:GetOpenFloors(player)
	end)
	FactoryServerService:SetManagerProvider(function(player: Player, floor: number): string?
		return ManagerServerService:GetAssigned(player, floor)
	end)
end

return Module
