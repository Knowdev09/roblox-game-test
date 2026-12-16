--!strict

const ContentProvider = game:GetService("ContentProvider")
const GuiService = game:GetService("GuiService")
const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BoostClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostClientService"
)
const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const TopbarClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/TopbarSystem/SystemPackage/TopbarClientService"
)

const EditProfileWindow = require("./EditProfileWindow")
const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")
const MachineWindows = require("./MachineWindows")
const ManagerReveal = require("./ManagerReveal")
const PlayerList = require("./PlayerList")
const ProfileWindow = require("./ProfileWindow")

const source = Vide.source

-- The loading screen stops waiting for images after this long.
const IMAGES_TIMEOUT_SECONDS = 10
const INCOME_SECONDS = 1
-- Admin boosts show in these rows of the boost list.
const SERVER_BOOST_ROWS: { [string]: string } = {
	Cash = "Cash",
	Luck = "Luck",
	MutationLuck = "Luck",
}

local Module = {}

const cash = source(0)
const income = source(0)
const diamonds = source(0)
const luck = source({} :: { [string]: number })
const boosts = source({} :: { [string]: number })
const serverBoostEnds = source({} :: { [string]: number })
const now = source(os.time())

-- The player's own boosts and the admin ones, by seconds left.
local function shownBoosts(): { [string]: number }
	const shown = table.clone(boosts())
	for key, endsAt in serverBoostEnds() do
		const row = SERVER_BOOST_ROWS[key]
		if row then
			shown[row] = math.max(shown[row] or 0, endsAt - now())
		end
	end
	return shown
end
const isDataLoaded = source(false)
const isLoadingShown = source(true)
local areImagesLoaded = false

function Module:Start()
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.hud({
			Cash = cash,
			Income = income,
			Diamonds = diamonds,
			Luck = luck,
			Boosts = shownBoosts,
			HasIndexReward = InterfaceWindowBindings.hasIndexReward,
		})
	end)
	InterfaceClientService:MountScreen(InterfaceScreens.playerList)
	PlayerList.ShowProfile = ProfileWindow.open
	ProfileWindow.Edit = EditProfileWindow.open
	task.spawn(PlayerList.hideRobloxListAsync)
	for _, name in InterfaceScreens.WindowNames do
		InterfaceClientService:MountScreen(function()
			return InterfaceScreens.window(
				name,
				InterfaceWindowBindings.forWindow(name, InterfaceScreens.windowLayout(name))
			)
		end)
	end
	InterfaceClientService:MountScreen(InterfaceScreens.confirm)
	for _, isShown in { ManagerReveal.isShown, MachineWindows.isRevealShown } do
		InterfaceClientService:AddCover(isShown)
	end
	InterfaceClientService:MountScreen(InterfaceScreens.managerReveal)
	InterfaceClientService:MountScreen(InterfaceScreens.capsuleReveal)
	InterfaceClientService:MountScreen(InterfaceScreens.mutationReveal)
	InterfaceClientService:MountScreen(InterfaceScreens.thanks)
	InterfaceClientService:MountScreen(InterfaceScreens.hoverCard)
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.rebirth(InterfaceWindowBindings.RebirthPlay, function()
			InterfaceWindowBindings.RebirthPlay(nil)
		end)
	end)
	InterfaceClientService:MountScreen(InterfaceScreens.notifications)
	local function hideLoading()
		isLoadingShown(false)
		InterfaceClientService:FinishLoading()
	end
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.loading({
			IsLoaded = isDataLoaded,
			IsShown = isLoadingShown,
			Skip = hideLoading,
			Finished = hideLoading,
		})
	end)

	-- Both draw above the loading screen: the jump button would cover Skip and
	-- the top bar icons the title. The icons would also cover windows
	-- on phones.
	Vide.root(function()
		Vide.effect(function()
			const isShown = isLoadingShown()
			GuiService.TouchControlsEnabled = not isShown
			TopbarClientService:SetEnabled(
				not isShown
					and not InterfaceClientService:IsHudCovered()
					and InterfaceClientService:IsHudPartShown("Topbar")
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
		while true do
			const factory = FactoryClientService:GetOwnState()
			income(if factory then factory:GetAttribute("Income") :: number? or 0 else 0)
			now(os.time())
			serverBoostEnds(BoostClientService:GetServerBoostEnds())
			task.wait(INCOME_SECONDS)
		end
	end)

	-- The server publishes the luck breakdown as JSON (see _LuckDisplaySetup).
	const player = Players.LocalPlayer
	local function readLuck()
		const encoded = player:GetAttribute("LuckBreakdown")
		const ok, decoded = pcall(function()
			return HttpService:JSONDecode(encoded :: string)
		end)
		luck(if ok and typeof(decoded) == "table" then decoded else {})
	end
	player:GetAttributeChangedSignal("LuckBreakdown"):Connect(readLuck)
	readLuck()

	task.spawn(function()
		const started = os.clock()
		const data = DataClientService:WaitForDataAsync()
		cash(data.Coins())
		data.Coins.Changed(function(coins: number)
			cash(coins)
		end)
		diamonds(data.Diamonds())
		data.Diamonds.Changed(function(amount: number)
			diamonds(amount)
		end)
		boosts(data.Boosts())
		data.Boosts.Changed(function()
			boosts(data.Boosts())
		end)
		InterfaceClientService:SetNotificationsEnabled(data.Settings.Notifications())
		data.Settings.Changed(function()
			InterfaceClientService:SetNotificationsEnabled(data.Settings.Notifications())
		end)
		InterfaceWindowBindings.connect(data)
		while not areImagesLoaded and os.clock() - started < IMAGES_TIMEOUT_SECONDS do
			task.wait()
		end
		isDataLoaded(true)
	end)
end

return Module
