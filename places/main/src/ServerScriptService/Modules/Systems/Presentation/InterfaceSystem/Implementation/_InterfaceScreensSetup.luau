--!strict

const ContentProvider = game:GetService("ContentProvider")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")

const source = Vide.source

-- How long the full loading bar shows before the loading screen hides.
const LOADED_HOLD_SECONDS = 0.6
-- The loading screen stops waiting for images after this long.
const IMAGES_TIMEOUT_SECONDS = 10

-- Every brainrot picture, the mutation the Index opens on first.
local function brainrotPictures(): { string }
	const pictures = {}
	for _, mutation in BrainrotCatalog.Mutations do
		for _, brainrot in BrainrotCatalog.Brainrots do
			table.insert(
				pictures,
				BrainrotCatalog.picture(mutation :: BrainrotCatalog.Mutation, brainrot.Name)
			)
		end
	end
	return pictures
end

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

	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.imageWarmup(InterfaceScreens.images())
	end)
	task.spawn(function()
		ContentProvider:PreloadAsync(InterfaceScreens.images() :: { any })
		areImagesLoaded = true
		-- Too many to make the loading screen wait for.
		ContentProvider:PreloadAsync(brainrotPictures() :: { any })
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
