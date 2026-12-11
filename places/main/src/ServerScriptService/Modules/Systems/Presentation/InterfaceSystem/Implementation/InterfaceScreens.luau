--!strict

--[[
	Builds the game's screens from their layouts and wires them to
	InterfaceClientService. Game state comes in as arguments, so a story can
	build the same screens with sample values.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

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

const spring = Vide.spring
const values = Vide.values

type Node = InterfaceLayout.Node

-- Windows other systems open by name.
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
	Right = { "Codes", "Floors" },
}
-- Opened from the top bar instead (see _InterfaceTopbarMediator).
const HIDDEN_HUD_BUTTONS = { "Right/Titles" }
-- Top center, just under the top bar: the bottom corners belong to the
-- touch thumbstick and jump button.
const CASH_ANCHOR = Vector2.new(0.5, 0)
const CASH_GAP = 8
-- The side columns end above this share of the screen height, where the
-- touch thumbstick and jump button start on short (phone) screens.
const COLUMN_BOTTOM_SHARE = 0.74

const HUD_DISPLAY_ORDER = 0
const WINDOW_DISPLAY_ORDER = 10
const CONFIRM_DISPLAY_ORDER = 20
const NOTIFICATIONS_DISPLAY_ORDER = 30
const LOADING_DISPLAY_ORDER = 40

const LOADING_STATUS = "Loading your factory..."
const LOADED_STATUS = "Ready!"
-- Share of the bar filled while data loads.
const LOADING_SHARE = 0.6

local Module = {}

Module.WindowNames = {} :: { string }
for name in WINDOWS do
	table.insert(Module.WindowNames, name)
end
table.sort(Module.WindowNames)

local function closeWindow()
	InterfaceClientService:CloseWindow()
end

export type LoadingProps = {
	IsLoaded: () -> boolean,
	IsShown: () -> boolean,
	Skip: () -> (),
}

--[[
	The HUD: window buttons and the cash plate, showing cash().
]]
function Module.hud(cash: () -> number): Instance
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
		Cash = {
			AnchorPoint = CASH_ANCHOR,
			Position = function()
				return UDim2.new(0.5, 0, 0, InterfaceScreen.topbarHeight() + CASH_GAP)
			end,
		},
		-- The columns keep their design height, so fewer buttons stay centered.
		["Left/UIListLayout"] = { VerticalAlignment = Enum.VerticalAlignment.Center },
		["Right/UIListLayout"] = { VerticalAlignment = Enum.VerticalAlignment.Center },
	}
	for _, path in HIDDEN_HUD_BUTTONS do
		bindings[path] = { Visible = false }
	end
	for column, names in HUD_BUTTONS do
		const node = InterfaceLayout.find(HudLayout :: any, column) :: Node
		const designPosition = node.Properties.Position :: UDim2
		const halfHeight = (node.Properties.Size :: UDim2).Y.Offset / 2
		bindings[column] = {
			-- Centered, unless that runs under the top bar or into the thumbstick.
			Position = function()
				const height = InterfaceScreen.viewport().Y
				const half = halfHeight * InterfaceScreen.partScale()
				const center = math.max(
					InterfaceScreen.topbarHeight() + half,
					math.min(height / 2, height * COLUMN_BOTTOM_SHARE - half)
				)
				return UDim2.new(designPosition.X, UDim.new(0, center))
			end,
		}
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

--[[
	The "Are you sure?" popup for InterfaceClientService:Confirm.
]]
function Module.confirm(): Instance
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

--[[
	The toasts for InterfaceClientService:Notify.
]]
function Module.notifications(): Instance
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

function Module.loading(props: LoadingProps): Instance
	const layout = LoadingLayout :: any
	const fillNode = InterfaceLayout.find(layout, "Center/Progress/Fill") :: Node
	const trackNode = InterfaceLayout.find(layout, "Center/Progress/Track") :: Node
	const fullWidth = (trackNode.Properties.Size :: UDim2).X.Offset
		- 2 * (fillNode.Properties.Position :: UDim2).X.Offset
	const fillHeight = (fillNode.Properties.Size :: UDim2).Y.Offset

	const fillWidth = spring(function()
		return if props.IsLoaded() then fullWidth else fullWidth * LOADING_SHARE
	end, 0.4)

	return InterfaceLayout.screen({
		Layout = layout,
		Visible = props.IsShown,
		DisplayOrder = LOADING_DISPLAY_ORDER,
		Bindings = {
			["Center/Progress/Fill"] = {
				Size = function()
					return UDim2.fromOffset(fillWidth(), fillHeight)
				end,
			},
			["Center/Status"] = {
				Text = function()
					return if props.IsLoaded() then LOADED_STATUS else LOADING_STATUS
				end,
			},
			["Skip/Button"] = {
				Activated = props.Skip,
			},
		},
	})
end

--[[
	The window with this name, shown while InterfaceClientService has it open.
	A window without bindings shows the design's sample contents.
]]
function Module.window(name: string, bindings: InterfaceLayout.Bindings?): Instance
	const layout = WINDOWS[name]
	if not layout then
		error(`No window named {name}`)
	end
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = InterfaceClientService:IsWindowOpen(name),
		Close = closeWindow,
		DisplayOrder = WINDOW_DISPLAY_ORDER,
		Bindings = bindings,
	})
end

--[[
	The layout of the window with this name.
]]
function Module.windowLayout(name: string): Node
	return WINDOWS[name]
end

return Module
