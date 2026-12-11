--!strict

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")

const source = Vide.source

-- How long the full loading bar shows before the loading screen hides.
const LOADED_HOLD_SECONDS = 0.6

local Module = {}

const cash = source(0)
const boosts = source({} :: { [string]: number })
const isDataLoaded = source(false)
const isLoadingShown = source(true)

function Module:Start()
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.hud(cash)
	end)
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.boosts(boosts)
	end)
	for _, name in InterfaceScreens.WindowNames do
		InterfaceClientService:MountScreen(function()
			return InterfaceScreens.window(
				name,
				InterfaceWindowBindings.forWindow(name, InterfaceScreens.windowLayout(name))
			)
		end)
	end
	InterfaceClientService:MountScreen(InterfaceScreens.confirm)
	InterfaceClientService:MountScreen(InterfaceScreens.thanks)
	InterfaceClientService:MountScreen(InterfaceScreens.notifications)
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.loading({
			IsLoaded = isDataLoaded,
			IsShown = isLoadingShown,
			Skip = function()
				isLoadingShown(false)
			end,
		})
	end)

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		cash(data.Coins())
		data.Coins.Changed(function(coins: number)
			cash(coins)
		end)
		boosts(data.Boosts())
		data.Boosts.Changed(function()
			boosts(data.Boosts())
		end)
		InterfaceWindowBindings.connect(data)
		isDataLoaded(true)
		task.wait(LOADED_HOLD_SECONDS)
		isLoadingShown(false)
	end)
end

return Module
