--!strict

--[[
	Builds the game's screens from their layouts and wires them to
	InterfaceClientService. Game state comes in as arguments, so a story can
	build the same screens with sample values.
]]

const UserInputService = game:GetService("UserInputService")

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

const BoostConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/Implementation/BoostConfig"
)

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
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

-- Space between the cash plate and the toasts below it.
const TOAST_GAP = 8
const TOAST_SPRING_PERIOD = 0.25
const TOAST_SPRING_DAMPING = 0.65
const TOAST_SLIDE_OFFSET = 60
const TOAST_START_SCALE = 0.7

-- Running boosts, shown bottom right; on touch, left of the right column
-- instead, clear of the jump button.
const BOOSTS = { "Cash", "Luck" }
const BOOST_ICONS: { [string]: string } = {
	Cash = "Shop/Window/List/PotionRow/CashPotion/Background/Icon",
	Luck = "Shop/Window/List/PotionRow/LuckPotion/Background/Icon",
}
const BOOST_PILL_SIZE = Vector2.new(210, 64)
const BOOSTS_MARGIN = 16
const BOOSTS_GAP = 8
const BOOST_FONT = Font.new(
	"rbxasset://fonts/families/GothamSSm.json",
	Enum.FontWeight.Heavy,
	Enum.FontStyle.Normal
)

const HUD_DISPLAY_ORDER = 0
const WINDOW_DISPLAY_ORDER = 10
const CONFIRM_DISPLAY_ORDER = 20
const THANKS_DISPLAY_ORDER = 25
-- Keeps the centered title clear of the close button.
const THANKS_TITLE_INSET = 60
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

local function formatTimeLeft(seconds: number): string
	const whole = math.ceil(seconds)
	if whole >= 3600 then
		return string.format("%d:%02d:%02d", whole // 3600, whole % 3600 // 60, whole % 60)
	end
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function boostPill(key: string, order: number, secondsLeft: () -> number): Instance
	const icon = (InterfaceLayout.find(ShopLayout :: any, BOOST_ICONS[key]) :: Node).Properties
	return create("Frame")({
		Name = key,
		BackgroundColor3 = Color3.fromRGB(24, 28, 42),
		BackgroundTransparency = 0.2,
		LayoutOrder = order,
		Size = UDim2.fromOffset(BOOST_PILL_SIZE.X, BOOST_PILL_SIZE.Y),
		Visible = function()
			return secondsLeft() > 0
		end,

		create("UICorner")({ CornerRadius = UDim.new(0, 14) }),
		create("UIStroke")({ Thickness = 2.5 }),
		create("ImageLabel")({
			BackgroundTransparency = 1,
			Image = icon.Image,
			ImageRectOffset = icon.ImageRectOffset,
			ImageRectSize = icon.ImageRectSize,
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.fromOffset(56, 56),
		}),
		create("TextLabel")({
			BackgroundTransparency = 1,
			FontFace = BOOST_FONT,
			Position = UDim2.fromOffset(66, 6),
			Size = UDim2.fromOffset(138, 26),
			Text = `{BoostConfig[key] or 2}x {key}`,
			TextColor3 = Color3.new(1, 1, 1),
			TextSize = 22,

			create("UIStroke")({ Thickness = 2 }),
		}),
		create("TextLabel")({
			BackgroundTransparency = 1,
			FontFace = BOOST_FONT,
			Position = UDim2.fromOffset(66, 32),
			Size = UDim2.fromOffset(138, 26),
			Text = function()
				return formatTimeLeft(secondsLeft())
			end,
			TextColor3 = Color3.fromRGB(255, 226, 110),
			TextSize = 20,

			create("UIStroke")({ Thickness = 2 }),
		}),
	})
end

local function boostsDisplay(boosts: () -> { [string]: number }): Instance
	const preferredInput = source(UserInputService.PreferredInput)
	cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		preferredInput(UserInputService.PreferredInput)
	end))
	const rightColumn = (InterfaceLayout.find(HudLayout :: any, "Right") :: Node).Properties
	const rightColumnEdge = -(rightColumn.Position :: UDim2).X.Offset
	const rightColumnWidth = (rightColumn.Size :: UDim2).X.Offset

	const pills = {}
	for order, key in BOOSTS do
		table.insert(
			pills,
			boostPill(key, order, function()
				return boosts()[key] or 0
			end)
		)
	end

	return create("Frame")({
		Name = "Boosts",
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		Position = function()
			if preferredInput() == Enum.PreferredInput.Touch then
				const scale = InterfaceScreen.partScale()
				return UDim2.new(
					1,
					-(rightColumnEdge + (rightColumnWidth + BOOSTS_GAP) * scale),
					0,
					InterfaceScreen.viewport().Y * COLUMN_BOTTOM_SHARE
				)
			end
			return UDim2.new(1, -BOOSTS_MARGIN, 1, -BOOSTS_MARGIN)
		end,
		Size = UDim2.fromOffset(BOOST_PILL_SIZE.X, (BOOST_PILL_SIZE.Y + BOOSTS_GAP) * #BOOSTS),

		create("UIScale")({ Scale = InterfaceScreen.partScale }),
		create("UIListLayout")({
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, BOOSTS_GAP),
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
		pills,
	})
end

export type LoadingProps = {
	IsLoaded: () -> boolean,
	IsShown: () -> boolean,
	Skip: () -> (),
}

--[[
	The HUD: window buttons, the cash plate showing cash(), and the running
	boosts with their seconds left.
]]
function Module.hud(cash: () -> number, boosts: () -> { [string]: number }): Instance
	const bindings: InterfaceLayout.Bindings = {
		[""] = { boostsDisplay(boosts) },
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
	The thank-you popup for InterfaceClientService:ShowThanks. It reuses the
	Confirm design with one centered button.
]]
function Module.thanks(): Instance
	local function close()
		InterfaceClientService:CloseThanks()
	end
	const yes = (InterfaceLayout.find(ConfirmLayout :: any, "Confirm/Window/Yes") :: Node).Properties
	const window = (InterfaceLayout.find(ConfirmLayout :: any, "Confirm/Window") :: Node).Properties
	const yesSize = yes.Size :: UDim2
	const windowWidth = (window.Size :: UDim2).X.Offset

	const gui = InterfaceLayout.window({
		Layout = ConfirmLayout :: any,
		IsOpen = function()
			return InterfaceClientService:GetThanks() ~= nil
		end,
		Close = close,
		DisplayOrder = THANKS_DISPLAY_ORDER,
		Bindings = {
			-- The design's icon is a warning sign, wrong for a thank-you.
			["Confirm/Window/Icon"] = { Visible = false },
			["Confirm/Window/Title"] = {
				Position = UDim2.fromOffset(THANKS_TITLE_INSET, 15),
				Size = UDim2.fromOffset(windowWidth - 2 * THANKS_TITLE_INSET, 37),
				Text = "Thank you!",
			},
			["Confirm/Window/Message"] = {
				TextWrapped = true,
				Text = function()
					return InterfaceClientService:GetThanks() or ""
				end,
			},
			["Confirm/Window/Yes"] = {
				Position = UDim2.new(
					0,
					(windowWidth - yesSize.X.Offset) / 2,
					(yes.Position :: UDim2).Y.Scale,
					(yes.Position :: UDim2).Y.Offset
				),
			},
			["Confirm/Window/Yes/Button"] = { Activated = close },
			["Confirm/Window/Yes/Button/Label"] = { Text = "Awesome!" },
			["Confirm/Window/No"] = { Visible = false },
		},
	})
	gui.Name = "ThanksUI"
	return gui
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
		-- Pops in from the right and fades in, then slides back out and fades.
		const hasEntered = source(false)
		task.defer(hasEntered, true)
		const shown = spring(function()
			return if hasEntered()
					and not InterfaceClientService:IsNotificationLeaving(notification.Id)
				then 1
				else 0
		end, TOAST_SPRING_PERIOD, TOAST_SPRING_DAMPING)
		local function hidden(): number
			return math.clamp(1 - shown(), 0, 1)
		end

		return InterfaceLayout.render(templates[notification.Kind], {
			[""] = { LayoutOrder = notification.Id },
			Background = {
				-- Centered, so the pop grows from the middle.
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.new(0.5, TOAST_SLIDE_OFFSET * (1 - shown()), 0.5, 0)
				end,
				ImageTransparency = hidden,
				create("UIScale")({
					Scale = function()
						return TOAST_START_SCALE + (1 - TOAST_START_SCALE) * shown()
					end,
				}),
			},
			["Background/Icon"] = { ImageTransparency = hidden },
			["Background/Message"] = { Text = notification.Text, TextTransparency = hidden },
			["Background/Message/UIStroke"] = { Transparency = hidden },
		})
	end)

	const cashHeight = (
		(InterfaceLayout.find(HudLayout :: any, "Cash") :: Node).Properties.Size :: UDim2
	).Y.Offset

	return InterfaceLayout.screen({
		Layout = InterfaceLayout.withoutItems(layout, "Toasts"),
		DisplayOrder = NOTIFICATIONS_DISPLAY_ORDER,
		Bindings = {
			Toasts = {
				-- Just under the cash plate, which sits under the top bar.
				Position = function()
					const top = InterfaceScreen.topbarHeight()
						+ CASH_GAP
						+ cashHeight * InterfaceScreen.partScale()
						+ TOAST_GAP
					return UDim2.new(0.5, 0, 0, top)
				end,
				-- Room for the toasts' slide and pop.
				ClipsDescendants = false,
				toasts,
			},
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
