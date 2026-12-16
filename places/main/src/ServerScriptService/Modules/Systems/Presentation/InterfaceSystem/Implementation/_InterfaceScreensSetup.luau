--!strict

const ContentProvider = game:GetService("ContentProvider")
const GuiService = game:GetService("GuiService")
const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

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
const RollScreens = require("./RollScreens")

const source = Vide.source

-- The loading screen stops waiting for images after this long.
const IMAGES_TIMEOUT_SECONDS = 10
-- Auto roll checks this often for a token to spend.
const AUTO_ROLL_SECONDS = 0.3

local Module = {}

const cash = source(0)
const tokens = source(0)
const rollFloor = source(0)
const floors = source(FactoryClientService.FirstFloor)
const luck = source({} :: { [string]: number })
const isDataLoaded = source(false)
const isLoadingShown = source(true)
local areImagesLoaded = false

-- The floor the player rolls: the one they picked, or their highest.
local function poolFloor(): number
	const highest = math.min(floors(), FactoryClientService.MaxFloor)
	const picked = rollFloor()
	return if picked >= FactoryClientService.FirstFloor and picked <= highest
		then picked
		else highest
end

local isRequesting = false
local function requestRoll()
	if isRequesting or RollScreens.isRolling() then
		return
	end
	isRequesting = true
	task.spawn(function()
		FactoryClientService:ActAsync("Roll")
		isRequesting = false
	end)
end

function Module:Start()
	InterfaceClientService:MountScreen(function()
		return RollScreens.hud({
			Cash = cash,
			Tokens = tokens,
			Luck = function()
				local total = 1
				for _, multiplier in luck() do
					total *= multiplier
				end
				return total
			end,
			PoolNumber = function()
				return poolFloor() - FactoryClientService.FirstFloor + 1
			end,
			UpgradeCount = function()
				return 0
			end,
			Roll = requestRoll,
			-- shortcut: steps through the open floors until the pool picker is wired.
			OpenPool = function()
				const next = poolFloor() + 1
				task.spawn(function()
					FactoryClientService:ActAsync(
						"SetRollFloor",
						if next > math.min(floors(), FactoryClientService.MaxFloor)
							then FactoryClientService.FirstFloor
							else next
					)
				end)
			end,
			OpenUpgrades = function()
				InterfaceClientService:ToggleWindow("Upgrades")
			end,
		})
	end)
	InterfaceClientService:MountScreen(RollScreens.overlay)
	InterfaceClientService:MountScreen(RollScreens.ultra)
	InterfaceClientService:MountScreen(RollScreens.mini)
	FactoryClientService.Rolled:Connect(function(result)
		RollScreens.play(result, function() end)
	end)
	task.spawn(function()
		while true do
			if RollScreens.isAuto() and tokens() > 0 then
				requestRoll()
			end
			task.wait(AUTO_ROLL_SECONDS)
		end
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
		tokens(data.Factory.RollTokens())
		rollFloor(data.Factory.RollFloor())
		floors(data.Factory.Floors())
		data.Factory.Changed(function()
			tokens(data.Factory.RollTokens())
			rollFloor(data.Factory.RollFloor())
			floors(data.Factory.Floors())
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
