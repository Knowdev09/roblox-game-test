--!strict

const RebirthServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthServerService"
)

const ManagerServerService = require("../SystemPackage/ManagerServerService")

local Module = {}

-- A rebirth wipes the floors, so their managers become free. It never takes
-- a manager away.
function Module:Init()
	RebirthServerService.Rebirthed:Connect(function(player: Player)
		ManagerServerService:ReleaseAll(player)
	end)
end

return Module
