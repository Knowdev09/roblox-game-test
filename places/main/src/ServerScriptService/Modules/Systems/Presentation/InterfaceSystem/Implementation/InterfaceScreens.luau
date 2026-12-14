--!strict

--[[
	Builds the game's screens from their layouts and wires them to
	InterfaceClientService. Game state comes in as arguments, so a story can
	build the same screens with sample values.
]]

const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const TutorialClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/SystemPackage/TutorialClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const InterfaceParts = require("./InterfaceParts")
const LoadingScreen = require("./LoadingScreen")
const MachineWindows = require("./MachineWindows")
const ManagerReveal = require("./ManagerReveal")
const PlayerList = require("./PlayerList")
const RebirthAnimation = require("./RebirthAnimation")

const AdminLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Admin")
const BackpackLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Backpack")
const BoostsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Boosts")
const CapsuleOpenLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/CapsuleOpen")
const CapsuleRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/CapsuleReveal")
const ConfirmLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Confirm")
const DailyRewardsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/DailyRewards")
const FloorManagerLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/FloorManager")
const FloorsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Floors")
const GiftPickerLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/GiftPicker")
const GroupRewardLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/GroupReward")
const HudLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/HUD")
const IndexLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Index")
const ManagerRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/ManagerReveal")
const MutateConfirmLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/MutateConfirm")
const MutationRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/MutationReveal")
const NotificationsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/Notifications")
const OfflineEarningsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/OfflineEarnings")
const RebirthLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Rebirth")
const SettingsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Settings")
const ThankYouLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/ThankYou")
const ShopLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Shop")
const SpinRewardLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/SpinReward")
const StarterPackLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/StarterPack")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")
const TutorialLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Tutorial")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
const spring = Vide.spring
const values = Vide.values

type Node = InterfaceLayout.Node

-- Windows other systems open by name.
const WINDOWS: { [string]: Node } = {
	CapsuleOpen = CapsuleOpenLayout :: any,
	DailyRewards = DailyRewardsLayout :: any,
	-- Its tiles are built from a sample tile at runtime.
	FloorManager = InterfaceLayout.withoutItems(
		FloorManagerLayout :: any,
		"FloorManager/Window/Managers"
	),
	-- Its rows are built from the sample rows at runtime.
	Floors = InterfaceLayout.withoutItems(FloorsLayout :: any, "Floors/Window/List"),
	-- Its player rows are built from the first sample row at runtime.
	GiftPicker = InterfaceLayout.withoutItems(
		InterfaceLayout.withoutItems(GiftPickerLayout :: any, "GiftPicker/Window/Players"),
		"GiftPicker/Window/Results"
	),
	GroupReward = GroupRewardLayout :: any,
	-- Its cards are built from the sample cards at runtime.
	Index = InterfaceLayout.withoutItems(IndexLayout :: any, "Index/Window/List"),
	MutateConfirm = MutateConfirmLayout :: any,
	OfflineEarnings = OfflineEarningsLayout :: any,
	Rebirth = RebirthLayout :: any,
	Settings = SettingsLayout :: any,
	Shop = ShopLayout :: any,
	SpinReward = SpinRewardLayout :: any,
	StarterPack = StarterPackLayout :: any,
	-- The design has five rows; the pass titles come after them.
	Titles = InterfaceLayout.withCopies(
		TitlesLayout :: any,
		"Titles/Window/List",
		"Title1",
		{ "Title6", "Title7" }
	),
}
-- HUD column (in the design) for each window button.
const HUD_BUTTONS: { [string]: { string } } = {
	Left = { "Shop", "Rebirth", "Index" },
	Right = { "Floors" },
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

-- On touch the boosts sit left of the right column, clear of the jump
-- button; elsewhere they keep the design's bottom-right corner.
const BOOSTS_GAP = 12
const BOOST_LIST = "Boosts"
-- Boost key to its row in the Boosts design.
const BOOST_ROWS: { [string]: string } = {
	Cash = "CashBoost",
	Luck = "LuckBoost",
}
-- How fast the tutorial bar follows the progress.
const TUTORIAL_FILL_PERIOD = 0.4
-- The design's box touches the hotbar.
const TUTORIAL_GAP = 12
-- Degrees a second the rays behind the thank-you icon turn.
const RAYS_SPEED = 30

const HUD_DISPLAY_ORDER = 0
const PLAYER_LIST_DISPLAY_ORDER = 5
const WINDOW_DISPLAY_ORDER = 10
const CONFIRM_DISPLAY_ORDER = 20
const REVEAL_DISPLAY_ORDER = 22
const THANKS_DISPLAY_ORDER = 25
const NOTIFICATIONS_DISPLAY_ORDER = 30
const REBIRTH_DISPLAY_ORDER = 35
const LOADING_DISPLAY_ORDER = 40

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

--[[
	The HUD: window buttons and the cash plate, showing cash() and
	the income() per second. The Index button shows a "!" while
	hasIndexReward().
]]
function Module.hud(
	cash: () -> number,
	income: () -> number,
	hasIndexReward: () -> boolean
): Instance
	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Visible = function()
				return not InterfaceClientService:IsHudCovered()
			end,
		},
		["Cash/Amount"] = {
			Text = function()
				return InterfaceFormat.formatCash(cash())
			end,
		},
		["Cash/Income"] = {
			Text = function()
				return InterfaceFormat.formatIncome(income())
			end,
		},
		["Cash/Plus/Button"] = {
			Activated = function()
				InterfaceClientService:OpenWindow("Shop", "Cash")
			end,
		},
		-- The "!" shows only when a system has something new to point at.
		["Left/Shop/Button/Badge"] = { Visible = false },
		["Left/Index/Button/Badge"] = { Visible = hasIndexReward },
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
			-- The player list takes the right column's place.
			Visible = if column == "Right"
				then function()
					return not PlayerList.isShown()
				end
				else true,
			-- Centered, unless that runs under the top bar or into the thumbstick.
			Position = function()
				const height = InterfaceScreen.viewport().Y
				const half = halfHeight * InterfaceScreen.partScale()
				const center = math.max(
					InterfaceScreen.topbarHeight() + half,
					math.min(height / 2, height * COLUMN_BOTTOM_SHARE - half)
				)
				return UDim2.new(
					designPosition.X.Scale,
					designPosition.X.Offset * InterfaceScreen.partScale(),
					0,
					center
				)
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
			["Confirm/Window/Message"] = { Text = message, TextWrapped = true },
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
	The running boosts and their time left, bottom right. boosts() holds the
	seconds left by boost key.
]]
function Module.boosts(boosts: () -> { [string]: number }): Instance
	const preferredInput = source(UserInputService.PreferredInput)
	cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		preferredInput(UserInputService.PreferredInput)
	end))
	const list = (InterfaceLayout.find(BoostsLayout :: any, BOOST_LIST) :: Node).Properties
	const designPosition = list.Position :: UDim2
	const rightColumn = (InterfaceLayout.find(HudLayout :: any, "Right") :: Node).Properties
	const rightColumnEdge = -(rightColumn.Position :: UDim2).X.Offset
	const rightColumnWidth = (rightColumn.Size :: UDim2).X.Offset

	const bindings: InterfaceLayout.Bindings = {
		[BOOST_LIST] = {
			Visible = function()
				return not InterfaceClientService:IsHudCovered()
			end,
			Position = function()
				if preferredInput() ~= Enum.PreferredInput.Touch then
					return designPosition
				end
				const scale = InterfaceScreen.partScale()
				return UDim2.new(
					1,
					-(rightColumnEdge + rightColumnWidth + BOOSTS_GAP) * scale,
					0,
					InterfaceScreen.viewport().Y * COLUMN_BOTTOM_SHARE
				)
			end,
			create("UIScale")({ Scale = InterfaceScreen.partScale }),
		},
		-- One running boost sits in the bottom row, nearest the corner.
		[`{BOOST_LIST}/UIListLayout`] = { VerticalAlignment = Enum.VerticalAlignment.Bottom },
	}
	for key, row in BOOST_ROWS do
		local function secondsLeft(): number
			return boosts()[key] or 0
		end
		bindings[`{BOOST_LIST}/{row}`] = {
			Visible = function()
				return secondsLeft() > 0
			end,
		}
		bindings[`{BOOST_LIST}/{row}/Background/Time`] = {
			Text = function()
				return formatTimeLeft(secondsLeft())
			end,
		}
	end

	return InterfaceLayout.screen({
		Layout = BoostsLayout :: any,
		Bindings = bindings,
		DisplayOrder = HUD_DISPLAY_ORDER,
	})
end

--[[
	The tutorial's box above the hotbar, with what guide() says. Hidden
	without one.
]]
function Module.tutorial(guide: () -> TutorialClientService.Guide?): Instance
	const layout = TutorialLayout :: any
	const design = InterfaceParts.nodeAt(layout, "Box").Properties
	const fill = InterfaceParts.nodeAt(layout, "Box/Progress/Fill").Properties
	const track = InterfaceParts.nodeAt(layout, "Box/Progress/Track").Properties
	const fillHeight = (fill.Size :: UDim2).Y.Offset
	const fullWidth = (track.Size :: UDim2).X.Offset - 2 * (fill.Position :: UDim2).X.Offset
	const progress = spring(function()
		const current = guide()
		return if current then current.Progress else 0
	end, TUTORIAL_FILL_PERIOD)

	const instruction = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, "Box/Instruction"))
	instruction.Text = function()
		const current = guide()
		return if current then current.Text else ""
	end
	const step = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, "Box/Step"))
	step.Text = function()
		const current = guide()
		return if current then `STEP {current.Step} / {current.StepCount}` else ""
	end
	return InterfaceLayout.screen({
		Layout = layout,
		Visible = function()
			return guide() ~= nil and not InterfaceClientService:IsHudCovered()
		end,
		DisplayOrder = HUD_DISPLAY_ORDER,
		Bindings = {
			Box = {
				-- The hotbar below shrinks on small screens, so the space for
				-- it does too.
				Position = function()
					const offset = (design.Position :: UDim2).Y.Offset - TUTORIAL_GAP
					return UDim2.new(0.5, 0, 1, offset * InterfaceScreen.partScale())
				end,
			},
			["Box/Instruction"] = instruction,
			["Box/Step"] = step,
			["Box/Progress/Fill"] = {
				-- Narrower than its round ends are tall, the slice breaks.
				Size = function()
					return UDim2.fromOffset(
						math.clamp(fullWidth * progress(), fillHeight, fullWidth),
						fillHeight
					)
				end,
				Visible = function()
					return progress() > 0
				end,
			},
		},
	})
end

--[[
	The list of players in the server (see PlayerList).
]]
function Module.playerList(): Instance
	return PlayerList.screen(PLAYER_LIST_DISPLAY_ORDER)
end

--[[
	Renames the second child called name under the node at path, so a
	binding can reach it: the Thank You design reuses Icon and Close.
]]
local function renameSecond(layout: Node, path: string, name: string, newName: string): Node
	const copy = table.clone(layout)
	local current = copy
	for part in string.gmatch(path, "[^/]+") do
		current.Children = table.clone(current.Children)
		for index, child in current.Children do
			if child.Name == part then
				const childCopy = table.clone(child)
				current.Children[index] = childCopy
				current = childCopy
				break
			end
		end
	end
	current.Children = table.clone(current.Children)
	local seen = 0
	for index, child in current.Children do
		if child.Name == name then
			seen += 1
			if seen == 2 then
				const renamed = table.clone(child)
				renamed.Name = newName
				current.Children[index] = renamed
			end
		end
	end
	return copy
end

--[[
	The thank-you popup for InterfaceClientService:ShowThanks: the item's
	icon, its name and what it gave.
]]
function Module.thanks(): Instance
	local layout = renameSecond(ThankYouLayout :: any, "ThankYou/Window", "Icon", "ItemIcon")
	layout = renameSecond(layout, "ThankYou/Window", "Close", "Done")
	const designIcon = (InterfaceLayout.find(layout, "ThankYou/Window/ItemIcon") :: Node).Properties
	const designTitle = (InterfaceLayout.find(layout, "ThankYou/Window/Title") :: Node).Properties.Text
	const designSubtitle = (InterfaceLayout.find(layout, "ThankYou/Window/Subtitle") :: Node).Properties.Text

	local function close()
		InterfaceClientService:CloseThanks()
	end
	local function current(): InterfaceClientService.Thanks?
		return InterfaceClientService:GetThanks()
	end

	const rayAngle = source(0)
	cleanup(RunService.Heartbeat:Connect(function(deltaTime: number)
		if current() then
			rayAngle((rayAngle() + RAYS_SPEED * deltaTime) % 360)
		end
	end))

	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = function()
			return current() ~= nil
		end,
		Close = close,
		DisplayOrder = THANKS_DISPLAY_ORDER,
		Bindings = {
			["ThankYou/Window/Rays"] = { Rotation = rayAngle },
			["ThankYou/Window/ItemIcon"] = {
				-- A product's own icon is a full image, not an atlas piece.
				Image = function()
					const purchase = current()
					return if purchase and purchase.Icon then purchase.Icon else designIcon.Image
				end,
				ImageRectOffset = function()
					const purchase = current()
					return if purchase and purchase.Icon
						then Vector2.zero
						else designIcon.ImageRectOffset
				end,
				ImageRectSize = function()
					const purchase = current()
					return if purchase and purchase.Icon
						then Vector2.zero
						else designIcon.ImageRectSize
				end,
			},
			["ThankYou/Window/ItemName"] = {
				Text = function()
					const purchase = current()
					return if purchase then purchase.ItemName else ""
				end,
			},
			["ThankYou/Window/Title"] = {
				Text = function()
					const purchase = current()
					return if purchase and purchase.From then "New gift!" else designTitle
				end,
			},
			["ThankYou/Window/Subtitle"] = {
				Text = function()
					const purchase = current()
					return if purchase and purchase.From
						then `From {purchase.From}`
						else designSubtitle
				end,
			},
			["ThankYou/Window/Gave"] = {
				Text = function()
					const purchase = current()
					return if purchase then purchase.Gave else ""
				end,
			},
			["ThankYou/Window/Done/Button"] = { Activated = close },
		},
	})
end

-- The admin panel's preview of an announcement, as a toast: real ones look the
-- same. It is wider than the other toasts and holds 200 characters.
local function announcementToast(): Node
	const preview =
		InterfaceLayout.find(AdminLayout :: any, "Admin/Window/AnnouncePage/Preview") :: Node
	const background = table.clone(preview)
	background.Name = "Background"
	background.Children = {}
	for _, child in preview.Children do
		const part = table.clone(child)
		part.Name = if child.Name == "Label" then "Message" else child.Name
		table.insert(background.Children, part)
	end
	return {
		ClassName = "Frame",
		Name = "Announcement",
		Properties = { BackgroundTransparency = 1, Size = preview.Properties.Size },
		Children = { background },
	}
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
	templates.Announcement = announcementToast()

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

		const template = templates[notification.Kind]
		const message =
			InterfaceParts.fitText(InterfaceParts.nodeAt(template, "Background/Message"))
		message.Text = notification.Text
		message.TextTransparency = hidden
		return InterfaceLayout.render(template, {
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
			["Background/Message"] = message,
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

function Module.managerReveal(): Instance
	return ManagerReveal.screen(REVEAL_DISPLAY_ORDER)
end

function Module.capsuleReveal(): Instance
	return MachineWindows.capsuleReveal(REVEAL_DISPLAY_ORDER)
end

function Module.mutationReveal(): Instance
	return MachineWindows.mutationReveal(REVEAL_DISPLAY_ORDER)
end

--[[
	The rebirth animation, over everything but the loading screen.
]]
function Module.rebirth(play: () -> RebirthAnimation.Play?, finished: () -> ()): Instance
	return RebirthAnimation.screen({ Play = play, Finished = finished }, REBIRTH_DISPLAY_ORDER)
end

function Module.loading(props: LoadingScreen.Props): Instance
	return LoadingScreen.screen(props, LOADING_DISPLAY_ORDER)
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
	The admin panel. Not in WINDOWS, because only admins get it.
]]
function Module.admin(layout: Node, bindings: InterfaceLayout.Bindings): Instance
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = InterfaceClientService:IsWindowOpen("Admin"),
		Close = closeWindow,
		DisplayOrder = WINDOW_DISPLAY_ORDER,
		Bindings = bindings,
	})
end

--[[
	Every image the layouts draw, once each.
]]
function Module.imagesOf(layouts: { Node }): { string }
	const images = {}
	local function collect(node: Node)
		const image = node.Properties.Image
		if image and image ~= "" and not table.find(images, image) then
			table.insert(images, image)
		end
		for _, child in node.Children do
			collect(child)
		end
	end
	for _, layout in layouts do
		collect(layout)
	end
	return images
end

--[[
	Every image the HUD, the windows and the popups draw, once each, with the
	Index's brainrot sheets.
]]
function Module.images(): { string }
	const layouts: { any } = {
		HudLayout,
		BackpackLayout,
		BoostsLayout,
		ConfirmLayout,
		ThankYouLayout,
		NotificationsLayout,
		ManagerRevealLayout,
		CapsuleRevealLayout,
		MutationRevealLayout,
		TutorialLayout,
		PlayerList.Layout,
		announcementToast(),
	}
	for _, layout in WINDOWS do
		table.insert(layouts, layout)
	end
	const images = BrainrotCatalog.sheetImages()
	for _, image in Module.imagesOf(layouts) do
		if not table.find(images, image) then
			table.insert(images, image)
		end
	end
	return images
end

--[[
	Draws each image as one nearly invisible pixel. Roblox only decodes an
	image when something draws it, so this makes windows open with their art.
]]
function Module.imageWarmup(images: { string }): Instance
	const pixels = {}
	for index, image in images do
		pixels[index] = create("ImageLabel")({
			BackgroundTransparency = 1,
			Image = image,
			ImageTransparency = 0.99,
			Position = UDim2.fromOffset(index, 0),
			Size = UDim2.fromOffset(1, 1),
		})
	end
	return create("Frame")({
		Name = "ImageWarmup",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		pixels,
	})
end

--[[
	The layout of the window with this name.
]]
function Module.windowLayout(name: string): Node
	return WINDOWS[name]
end

return Module
