--!strict

const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const MachineClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MachineSystem/SystemPackage/MachineClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const MachineWindows = require("./MachineWindows")

local Module = {}

-- During Init: a purchase from an earlier visit can be waiting.
function Module:Init()
	FactoryClientService.MachineRequested:Connect(MachineWindows.use)
	MachineClientService.PrizeWon:Connect(MachineWindows.showPrize)
	MachineClientService.CapsuleOpened:Connect(MachineWindows.showCapsule)
	InterfaceClientService.WindowChanged:Connect(function(name: string?)
		if name then
			MachineWindows.hideReveals()
		end
	end)
end

return Module
