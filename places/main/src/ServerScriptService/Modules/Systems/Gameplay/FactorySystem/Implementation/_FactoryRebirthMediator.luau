--!strict

--[[
	A rebirth tears the factory down and brings the player back to their
	plot's entrance. Managers leave their floors but stay owned.
]]

const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)
const PlotServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotServerService"
)
const RebirthServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthServerService"
)

const FactoryServerService = require("../SystemPackage/FactoryServerService")

local Module = {}

function Module:Init()
	RebirthServerService.Rebirthed:Connect(function(player: Player)
		ManagerServerService:ReleaseAll(player)
		FactoryServerService:Reset(player)
		PlotServerService:SendHome(player)
	end)
end

return Module
