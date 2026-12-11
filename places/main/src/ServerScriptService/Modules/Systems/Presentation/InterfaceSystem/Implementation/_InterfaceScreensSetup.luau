--!strict

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")

const CodesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Codes")
const ConfirmLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Confirm")
const DailyRewardsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/DailyRewards")
const FloorsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Floors")
const GroupRewardLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/GroupReward")
const HudLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/HUD")
const IndexLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Index")
const LoadingLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Loading")
const NotificationsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/Notifications")
const OfflineEarningsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/OfflineEarnings")
const RebirthLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Rebirth")
const SettingsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Settings")
const ShopLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Shop")
const StarterPackLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/StarterPack")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

const source = Vide.source
const spring = Vide.spring
const values = Vide.values

type Node = InterfaceLayout.Node

-- Windows other systems open by name. Each fills in its own contents later;
-- until then the design's sample contents show.
const WINDOWS: { [string]: Node } = {
	Codes = CodesLayout :: any,
	DailyRewards = DailyRewardsLayout :: any,
	Floors = FloorsLayout :: any,
	GroupReward = GroupRewardLayout :: any,
	Index = IndexLayout :: any,
	OfflineEarnings = OfflineEarningsLayout :: any,
	Rebirth = RebirthLayout :: any,
	Settings = SettingsLayout :: any,
	Shop = ShopLayout :: any,
	StarterPack = StarterPackLayout :: any,
	Titles = TitlesLayout :: any,
}
-- HUD column (in the design) for each window button.
const HUD_BUTTONS: { [string]: { string } } = {
	Left = { "Shop", "Rebirth", "Index" },
	Right = { "Titles", "Codes", "Floors" },
}

const HUD_DISPLAY_ORDER = 0
const WINDOW_DISPLAY_ORDER = 10
const CONFIRM_DISPLAY_ORDER = 20
const NOTIFICATIONS_DISPLAY_ORDER = 30
const LOADING_DISPLAY_ORDER = 40

const LOADING_STATUS = "Loading your factory..."
const LOADED_STATUS = "Ready!"
-- Share of the bar filled while data loads, and how long the full bar shows.
const LOADING_SHARE = 0.6
const LOADED_HOLD_SECONDS = 0.6

local Module = {}

const cash = source(0)
const isDataLoaded = source(false)
const isLoadingShown = source(true)

local function closeWindow()
	InterfaceClientService:CloseWindow()
end

local function hud(): Instance
	const bindings: InterfaceLayout.Bindings = {
		["Cash/Amount"] = {
			Text = function()
				return InterfaceFormat.formatCash(cash())
			end,
		},
		-- Income comes from the factory, which is not built yet.
		["Cash/Income"] = { Text = InterfaceFormat.formatIncome(0) },
		["Cash/Plus/Button"] = {
			Activated = function()
				InterfaceClientService:OpenWindow("Shop")
			end,
		},
		-- The "!" shows only when a system has something new to point at.
		["Left/Shop/Button/Badge"] = { Visible = false },
	}
	for column, names in HUD_BUTTONS do
		for _, name in names do
			bindings[`{column}/{name}/Button`] = {
				Activated = function()
					InterfaceClientService:ToggleWindow(name)
				end,
			}
		end
	end

	return InterfaceLayout.screen({
		Layout = HudLayout :: any,
		Bindings = bindings,
		DisplayOrder = HUD_DISPLAY_ORDER,
	})
end

local function confirm(): Instance
	local function message(): string
		const request = InterfaceClientService:GetConfirmRequest()
		return if request then request.Message else ""
	end

	local function close()
		InterfaceClientService:CloseConfirm()
	end

	return InterfaceLayout.window({
		Layout = ConfirmLayout :: any,
		IsOpen = function()
			return InterfaceClientService:GetConfirmRequest() ~= nil
		end,
		Close = close,
		DisplayOrder = CONFIRM_DISPLAY_ORDER,
		Bindings = {
			["Confirm/Window/Message"] = { Text = message },
			["Confirm/Window/Yes/Button"] = {
				Activated = function()
					const request = InterfaceClientService:GetConfirmRequest()
					close()
					if request then
						request.OnConfirm()
					end
				end,
			},
			["Confirm/Window/No/Button"] = { Activated = close },
		},
	})
end

local function notificationsScreen(): Instance
	const layout = NotificationsLayout :: any
	-- The design shows one sample toast of each kind; they become templates.
	const templates: { [string]: Node } = {}
	for _, kind in { "Success", "Error", "Mutation", "Info" } do
		templates[kind] = InterfaceLayout.find(layout, `Toasts/{kind}`) :: Node
	end

	const toasts = values(function()
		return InterfaceClientService:GetNotifications()
	end, function(notification)
		return InterfaceLayout.render(templates[notification.Kind], {
			[""] = { LayoutOrder = notification.Id },
			["Background/Message"] = { Text = notification.Text },
		})
	end)

	return InterfaceLayout.screen({
		Layout = InterfaceLayout.withoutItems(layout, "Toasts"),
		DisplayOrder = NOTIFICATIONS_DISPLAY_ORDER,
		Bindings = {
			Toasts = { toasts },
		},
	})
end

local function loading(): Instance
	const layout = LoadingLayout :: any
	const fillNode = InterfaceLayout.find(layout, "Center/Progress/Fill") :: Node
	const trackNode = InterfaceLayout.find(layout, "Center/Progress/Track") :: Node
	const fullWidth = (trackNode.Properties.Size :: UDim2).X.Offset
		- 2 * (fillNode.Properties.Position :: UDim2).X.Offset
	const fillHeight = (fillNode.Properties.Size :: UDim2).Y.Offset

	const fillWidth = spring(function()
		return if isDataLoaded() then fullWidth else fullWidth * LOADING_SHARE
	end, 0.4)

	return InterfaceLayout.screen({
		Layout = layout,
		Visible = isLoadingShown,
		DisplayOrder = LOADING_DISPLAY_ORDER,
		Bindings = {
			["Center/Progress/Fill"] = {
				Size = function()
					return UDim2.fromOffset(fillWidth(), fillHeight)
				end,
			},
			["Center/Status"] = {
				Text = function()
					return if isDataLoaded() then LOADED_STATUS else LOADING_STATUS
				end,
			},
			["Skip/Button"] = {
				Activated = function()
					isLoadingShown(false)
				end,
			},
		},
	})
end

function Module:Start()
	InterfaceClientService:MountScreen(hud)
	for name, layout in WINDOWS do
		InterfaceClientService:MountScreen(function()
			return InterfaceLayout.window({
				Layout = layout,
				IsOpen = InterfaceClientService:IsWindowOpen(name),
				Close = closeWindow,
				DisplayOrder = WINDOW_DISPLAY_ORDER,
			})
		end)
	end
	InterfaceClientService:MountScreen(confirm)
	InterfaceClientService:MountScreen(notificationsScreen)
	InterfaceClientService:MountScreen(loading)

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		cash(data.Coins())
		data.Coins.Changed(function(coins: number)
			cash(coins)
		end)
		isDataLoaded(true)
		task.wait(LOADED_HOLD_SECONDS)
		isLoadingShown(false)
	end)
end

return Module
