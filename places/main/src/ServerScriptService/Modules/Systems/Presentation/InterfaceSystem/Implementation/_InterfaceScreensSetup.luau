--!strict

const ContentProvider = game:GetService("ContentProvider")
const GuiService = game:GetService("GuiService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const TopbarClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/TopbarSystem/SystemPackage/TopbarClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")
const LoadingAnimation = require("./LoadingAnimation")
const ManagerReveal = require("./ManagerReveal")

const source = Vide.source

-- Long enough for the penguin's last jump and dab.
const LOADED_HOLD_SECONDS = LoadingAnimation.FinaleSeconds
-- The loading screen stops waiting for images after this long.
const IMAGES_TIMEOUT_SECONDS = 10

local Module = {}

const cash = source(0)
const boosts = source({} :: { [string]: number })
const isDataLoaded = source(false)
const isLoadingShown = source(true)
local areImagesLoaded = false

function Module:Start()
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.hud(cash, InterfaceWindowBindings.hasIndexReward)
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
	InterfaceClientService:MountScreen(InterfaceScreens.managerReveal)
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

	-- Both draw above the loading screen: the jump button would cover Skip and
	-- the top bar icons the title. The icons would also cover the Floor
	-- Manager's header and the manager reveal's count on short screens.
	const isFloorManagerOpen = InterfaceClientService:IsWindowOpen("FloorManager")
	Vide.root(function()
		Vide.effect(function()
			const isShown = isLoadingShown()
			GuiService.TouchControlsEnabled = not isShown
			TopbarClientService:SetEnabled(
				not isShown and not isFloorManagerOpen() and not ManagerReveal.isShown()
			)
		end)
	end)

	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.imageWarmup(InterfaceScreens.images())
	end)
	task.spawn(function()
		ContentProvider:PreloadAsync(InterfaceScreens.images() :: { any })
		areImagesLoaded = true
	end)

	task.spawn(function()
		const started = os.clock()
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
		while not areImagesLoaded and os.clock() - started < IMAGES_TIMEOUT_SECONDS do
			task.wait()
		end
		isDataLoaded(true)
		task.wait(LOADED_HOLD_SECONDS)
		isLoadingShown(false)
	end)
end

return Module
