--!strict

const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const ManagerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerClientService"
)

const FloorManagerWindow = require("./FloorManagerWindow")
const ManagerReveal = require("./ManagerReveal")

local Module = {}

-- During Init: managers can be waiting when the player joins.
function Module:Init()
	ManagerClientService.Received:Connect(ManagerReveal.show)
	FactoryClientService.ManagerRequested:Connect(FloorManagerWindow.openOn)
end

return Module
