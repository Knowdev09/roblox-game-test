--!strict

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const TutorialClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/SystemPackage/TutorialClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")

local Module = {}

function Module:Init()
	const guide = Vide.source(TutorialClientService:GetGuide())
	TutorialClientService.GuideChanged:Connect(guide)
	TutorialClientService.Completed:Connect(function()
		InterfaceClientService:Notify("Success", "Tutorial complete!")
		if InterfaceWindowBindings.canBuyStarterPack() then
			InterfaceClientService:OpenWindow("StarterPack")
		end
	end)
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.tutorial(guide)
	end)
end

return Module
