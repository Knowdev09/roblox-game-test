--!strict

const ManagerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerClientService"
)

const ManagerReveal = require("./ManagerReveal")

local Module = {}

-- During Init: managers can be waiting when the player joins.
function Module:Init()
	ManagerClientService.Received:Connect(ManagerReveal.show)
end

return Module
