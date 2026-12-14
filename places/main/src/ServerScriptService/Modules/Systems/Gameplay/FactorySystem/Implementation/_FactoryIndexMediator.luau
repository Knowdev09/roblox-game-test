--!strict

const IndexServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/IndexSystem/SystemPackage/IndexServerService"
)

const FactoryServerService = require("../SystemPackage/FactoryServerService")

local Module = {}

function Module:Init()
	FactoryServerService.Made:Connect(function(player: Player, entryKey: string)
		IndexServerService:Discover(player, entryKey)
	end)
end

return Module
