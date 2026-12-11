--!strict

const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)
const InterfaceLayout = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceLayout"
)

const SoundClientService = require("../SystemPackage/SoundClientService")

local Module = {}

function Module:Init()
	InterfaceLayout.ButtonFeedback:Connect(function(kind: string)
		SoundClientService:Play(kind)
	end)
	InterfaceClientService.WindowChanged:Connect(function(name: string?)
		SoundClientService:Play(if name then "WindowOpen" else "WindowClose")
	end)
	InterfaceClientService.ConfirmShown:Connect(function()
		SoundClientService:Play("Confirm")
	end)
	-- Toast cues are named after the toast kinds.
	InterfaceClientService.Notified:Connect(function(kind: string)
		SoundClientService:Play(kind)
	end)
end

return Module
