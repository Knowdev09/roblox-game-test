--!strict

--[[
	Builds the game's screens from their layouts and wires them to
	InterfaceClientService. Game state comes in as arguments, so a story can
	build the same screens with sample values.
]]

const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")
const TextService = game:GetService("TextService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const TutorialClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/SystemPackage/TutorialClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const HudExtras = require("./HudExtras")
const InterfaceParts = require("./InterfaceParts")
const LoadingScreen = require("./LoadingScreen")
const MachineWindows = require("./MachineWindows")
const ManagerReveal = require("./ManagerReveal")
const PlayerList = require("./PlayerList")
const ProfileWindow = require("./ProfileWindow")
const PlotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotClientService"
)
const RebirthAnimation = require("./RebirthAnimation")

const BackpackLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Backpack")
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
const FavoritePopupLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/FavoritePopup")
const HoverCardLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/HoverCard")
const GroupRewardPopupLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/GroupRewardPopup")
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
const EditProfileLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/EditProfile")
const LuckTooltipLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/LuckTooltip")
const PlayerPopoverLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/PlayerPopover")
const ProfileLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Profile")
const OfflineEarningsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/OfflineEarnings")
const RebirthLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Rebirth")
const SettingsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Settings")
const ThankYouLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/ThankYou")
const ShopLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Shop")
const ShopStarterPackOwnedLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/ShopStarterPackOwned")
const SpinRewardLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/SpinReward")
const StarterPackPopupLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/StarterPackPopup")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")
const TutorialLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Tutorial")

const cleanup = Vide.cleanup
const create = Vide.create
const effect = Vide.effect
const source = Vide.source
const spring = Vide.spring
const values = Vide.values

type Node = InterfaceLayout.Node

-- Windows other systems open by name.
const WINDOWS: { [string]: Node } = {
	CapsuleOpen = CapsuleOpenLayout :: any,
	DailyRewards = DailyRewardsLayout :: any,
	EditProfile = EditProfileLayout :: any,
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
	Favorite = FavoritePopupLayout :: any,
	GroupReward = GroupRewardPopupLayout :: any,
	-- Its cards are built from the sample cards at runtime.
	Index = InterfaceLayout.withoutItems(IndexLayout :: any, "Index/Window/List"),
	MutateConfirm = MutateConfirmLayout :: any,
	OfflineEarnings = OfflineEarningsLayout :: any,
	Profile = ProfileLayout :: any,
	Rebirth = RebirthLayout :: any,
	Settings = SettingsLayout :: any,
	Shop = ShopLayout :: any,
	SpinReward = SpinRewardLayout :: any,
	StarterPack = StarterPackPopupLayout :: any,
	-- The design has five rows; the pass titles come after them.
	Titles = InterfaceLayout.withCopies(
		TitlesLayout :: any,
		"Titles/Window/List",
		"Title1",
		{ "Title6", "Title7" }
	),
}
-- Window parts drawn with this game's own images instead of borrowed atlas art.
const WINDOW_ART: { [string]: { [string]: string } } = {
	CapsuleOpen = {
		["CapsuleOpen/Window/Icon"] = InterfaceParts.Art.Capsule,
		["CapsuleOpen/Window/Capsule"] = InterfaceParts.Art.Capsule,
	},
	Floors = { ["Floors/Window/Icon"] = InterfaceParts.Art.Elevator },
	MutateConfirm = { ["MutateConfirm/Window/Icon"] = InterfaceParts.Art.MutationMachine },
	SpinReward = { ["SpinReward/Window/Icon"] = InterfaceParts.Art.Wheel },
}
-- HUD column (in the design) for each window button.
const HUD_BUTTONS: { [string]: { string } } = {
	Left = { "Shop", "Rebirth", "Index" },
	Right = { "Floors" },
}
-- Opened from the top bar instead (see _InterfaceTopbarMediator).
const HIDDEN_HUD_BUTTONS = { "Right/Titles" }
-- Home sits top center, just under the top bar: the bottom corners belong
-- to the touch thumbstick and jump button.
const HOME_GAP = 8
-- The left buttons in a row, with the currencies under them.
const LEFT_ROW_GAP = 12
const CURRENCIES_GAP = 14
const STATUS_MARGIN = 16
-- The side columns end above this share of the screen height, where the
-- touch thumbstick and jump button start on short (phone) screens.
const COLUMN_BOTTOM_SHARE = 0.74

-- Space between the Home button and the toasts below it.
const TOAST_GAP = 8
const TOAST_SPRING_PERIOD = 0.25
const TOAST_SPRING_DAMPING = 0.65
const TOAST_START_SCALE = 0.7
-- Wide enough for a 200-character announcement in a few lines, and never
-- wider than this share of the screen.
const TOAST_MAX_WIDTH = 1100
const TOAST_SCREEN_SHARE = 0.9
const TOAST_TEXT_SIZE = 34
const TOAST_FONT = Font.new(
	"rbxasset://fonts/families/GothamSSm.json",
	Enum.FontWeight.Heavy,
	Enum.FontStyle.Normal
)
const TOAST_COLORS: { [InterfaceClientService.NotificationKind]: Color3 } = {
	Success = Color3.fromRGB(91, 230, 91),
	Error = Color3.fromRGB(255, 90, 110),
	Mutation = Color3.fromRGB(255, 210, 78),
	Info = Color3.fromRGB(124, 211, 255),
	Announcement = Color3.fromRGB(255, 255, 255),
}
-- Announcements stay this big however long they are; they wrap instead.
const ANNOUNCEMENT_TEXT_SIZE = 40
-- The same face as TOAST_FONT, for measuring text without yielding.
const MEASURE_FONT = Enum.Font.GothamBlack
const SENDER_COLOR = "#5BE65B"
-- As tall as the text, like Roblox's own verified badge in chat.
const BADGE_SIZE = ANNOUNCEMENT_TEXT_SIZE
const BADGE_GAP = 8
-- The player list's Verified badge, shown after an owner's name.
const OWNER_BADGE_IMAGE = "rbxassetid://71628314212841"
const OWNER_BADGE_OFFSET = Vector2.new(595, 64)
const OWNER_BADGE_RECT = Vector2.new(32, 32)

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
const HOVER_DISPLAY_ORDER = 24
-- Pixels between the mouse and the hover card.
const HOVER_OFFSET = 18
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

--[[
	The HUD: window buttons in a row on the left with the cash and diamonds
	under them, luck and potions in the bottom left corner, the Home button
	top center, and Floors on the right. The Index button shows a "!" while HasIndexReward().
]]
export type HudProps = {
	Cash: () -> number,
	Income: () -> number,
	Diamonds: () -> number,
	-- Each luck source's multiplier, by source name.
	Luck: () -> { [string]: number },
	-- Running boosts' seconds left, by boost key.
	Boosts: () -> { [string]: number },
	HasIndexReward: () -> boolean,
}

-- A full-screen holder that shows one HUD part only while the focus allows it.
local function hudPart(part: string, child: Instance): Frame
	return create("Frame")({
		Name = part,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = function()
			return InterfaceClientService:IsHudPartShown(part)
		end,

		child,
	})
end

function Module.hud(props: HudProps): Instance
	const leftNode = InterfaceLayout.find(HudLayout :: any, "Left") :: Node
	const leftX = (leftNode.Properties.Position :: UDim2).X.Offset
	const buttonSize = (InterfaceLayout.find(HudLayout :: any, "Left/Shop") :: Node).Properties.Size :: UDim2
	const leftCount = #HUD_BUTTONS.Left
	const rowWidth = buttonSize.X.Offset * leftCount + LEFT_ROW_GAP * (leftCount - 1)
	const rowHeight = buttonSize.Y.Offset
	const groupHeight = rowHeight + CURRENCIES_GAP + HudExtras.CurrenciesSize.Y

	-- Centered, unless that runs under the top bar or into the thumbstick.
	local function columnCenter(halfHeight: number): number
		const height = InterfaceScreen.viewport().Y
		const half = halfHeight * InterfaceScreen.partScale()
		return math.max(
			InterfaceScreen.topbarHeight() + half,
			math.min(height / 2, height * COLUMN_BOTTOM_SHARE - half)
		)
	end
	local function leftTop(): number
		return columnCenter(groupHeight / 2) - groupHeight / 2 * InterfaceScreen.partScale()
	end

	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Visible = function()
				return not InterfaceClientService:IsHudCovered()
			end,
			hudPart(
				"Home",
				HudExtras.home({
					Activated = function()
						PlotClientService:GoHome()
					end,
					Position = function()
						return UDim2.new(0.5, 0, 0, InterfaceScreen.topbarHeight() + HOME_GAP)
					end,
				})
			),
			hudPart(
				"Currencies",
				HudExtras.currencies({
					Cash = props.Cash,
					Income = props.Income,
					Diamonds = props.Diamonds,
					OpenCashShop = function()
						InterfaceClientService:OpenWindow("Shop", "Cash")
					end,
					Position = function()
						const scale = InterfaceScreen.partScale()
						return UDim2.fromOffset(
							leftX * scale,
							leftTop() + (rowHeight + CURRENCIES_GAP) * scale
						)
					end,
				})
			),
			hudPart(
				"Status",
				HudExtras.status({
					Luck = props.Luck,
					Boosts = props.Boosts,
					OpenPotions = function()
						InterfaceClientService:OpenWindow("Shop", "Potions")
					end,
					Position = function()
						const scale = InterfaceScreen.partScale()
						return UDim2.new(0, leftX * scale, 1, -STATUS_MARGIN * scale)
					end,
				})
			),
		},
		-- Replaced by the currency stack.
		Cash = { Visible = false },
		-- The "!" shows only when a system has something new to point at.
		["Left/Shop/Button/Badge"] = { Visible = false },
		["Left/Index/Button/Badge"] = { Visible = props.HasIndexReward },
		["Right/Floors/Button/Icon"] = InterfaceParts.image(InterfaceParts.Art.Elevator),
		Left = {
			Visible = function()
				return InterfaceClientService:IsHudPartShown("Menu")
			end,
			AnchorPoint = Vector2.zero,
			Size = UDim2.fromOffset(rowWidth, rowHeight),
			Position = function()
				return UDim2.fromOffset(leftX * InterfaceScreen.partScale(), leftTop())
			end,
		},
		["Left/UIListLayout"] = {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, LEFT_ROW_GAP),
			VerticalAlignment = Enum.VerticalAlignment.Center,
		},
		-- The column keeps its design height, so fewer buttons stay centered.
		["Right/UIListLayout"] = { VerticalAlignment = Enum.VerticalAlignment.Center },
	}
	for _, path in HIDDEN_HUD_BUTTONS do
		bindings[path] = { Visible = false }
	end

	const rightNode = InterfaceLayout.find(HudLayout :: any, "Right") :: Node
	const rightPosition = rightNode.Properties.Position :: UDim2
	const rightHalfHeight = (rightNode.Properties.Size :: UDim2).Y.Offset / 2
	bindings.Right = {
		-- The player list takes the right column's place.
		Visible = function()
			return not PlayerList.isShown() and InterfaceClientService:IsHudPartShown("Floors")
		end,
		Position = function()
			return UDim2.new(
				rightPosition.X.Scale,
				rightPosition.X.Offset * InterfaceScreen.partScale(),
				0,
				columnCenter(rightHalfHeight)
			)
		end,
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

	local function isWaiting(): boolean
		const current = guide()
		return current ~= nil and current.IsWaiting
	end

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
			-- A window would sit on top of the box.
			return guide() ~= nil
				and not InterfaceClientService:IsHudCovered()
				and InterfaceClientService:GetOpenWindow() == nil
		end,
		DisplayOrder = HUD_DISPLAY_ORDER,
		Bindings = {
			Box = {
				-- Above the hotbar while there is somewhere to go; in the middle
				-- of the screen while the player waits. The hotbar shrinks on
				-- small screens, so the space for it does too.
				AnchorPoint = function()
					return if isWaiting() then Vector2.new(0.5, 0.5) else design.AnchorPoint
				end,
				Position = function()
					if isWaiting() then
						return UDim2.fromScale(0.5, 0.5)
					end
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
	The card beside the mouse while it is over something with hover info
	(InterfaceClientService:ShowHover). Without a mouse nothing hovers.
]]
function Module.hoverCard(): Instance
	const card = InterfaceParts.nodeAt(HoverCardLayout :: any, "HoverCard/NoStats").Properties
	const cardSize = card.Size :: UDim2
	const mouse = source(Vector2.zero)
	local layer: GuiObject? = nil

	local function info(): InterfaceClientService.HoverInfo?
		return InterfaceClientService:GetHover()
	end
	-- Follows the mouse only while the card shows.
	effect(function()
		if not info() then
			return
		end
		cleanup(RunService.PreRender:Connect(function()
			const origin = if layer then layer.AbsolutePosition else Vector2.zero
			mouse(UserInputService:GetMouseLocation() - GuiService:GetGuiInset() - origin)
		end))
	end)
	local function text(field: "Name" | "Chance" | "Rarity" | "Footer"): () -> string
		return function()
			const current = info()
			return if current then current[field] else ""
		end
	end

	const gui = InterfaceLayout.screen({
		Layout = HoverCardLayout :: any,
		Visible = function()
			return info() ~= nil
		end,
		DisplayOrder = HOVER_DISPLAY_ORDER,
		Bindings = {
			HoverCard = {
				AnchorPoint = Vector2.zero,
				Size = cardSize,
				-- Below and right of the pointer, or left of it near the
				-- right edge.
				Position = function()
					const width = cardSize.X.Offset * InterfaceScreen.partScale()
					const at = mouse()
					const x = if at.X + HOVER_OFFSET + width > InterfaceScreen.viewport().X
						then at.X - HOVER_OFFSET - width
						else at.X + HOVER_OFFSET
					return UDim2.fromOffset(x, at.Y + HOVER_OFFSET)
				end,
			},
			["HoverCard/WithStats"] = { Visible = false },
			["HoverCard/NoStats"] = { Position = UDim2.fromOffset(0, 0) },
			["HoverCard/NoStats/ItemName"] = { Text = text("Name") },
			["HoverCard/NoStats/Chance"] = { Text = text("Chance") },
			["HoverCard/NoStats/Rarity"] = { Text = text("Rarity") },
			["HoverCard/NoStats/Footer"] = { Text = text("Footer") },
		},
	})
	layer = gui :: GuiObject
	return gui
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

-- In the toasts' own units, which the screen's UIScale grows.
local function toastWidth(): number
	return math.min(
		TOAST_MAX_WIDTH,
		InterfaceScreen.viewport().X * TOAST_SCREEN_SHARE / InterfaceScreen.partScale()
	)
end

local function measure(text: string, width: number?): Vector2
	return TextService:GetTextSize(
		text,
		ANNOUNCEMENT_TEXT_SIZE,
		MEASURE_FONT,
		Vector2.new(width or math.huge, math.huge)
	)
end

local function escapeRichText(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- An announcement: the sender's username, the verified badge if they are an
-- owner, then the message, wrapped like a chat line.
local function announcementToast(
	notification: InterfaceClientService.Notification,
	sender: InterfaceClientService.Sender,
	hidden: () -> number
): { [any]: any }
	const isOwner = PlayerList.isOwner(sender.UserId)
	-- Spaces that leave room for the badge after the name.
	const spaceWidth = measure("a a").X - measure("aa").X
	const spacer =
		string.rep(" ", if isOwner then math.ceil((BADGE_SIZE + 2 * BADGE_GAP) / spaceWidth) else 1)
	const nameWidth = measure(sender.Name).X
	const lineHeight = measure("A").Y

	local function message(): string
		const count = InterfaceClientService:GetNotificationCount(notification.Id)
		return if count > 1 then `{notification.Text} (x{count})` else notification.Text
	end

	return {
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = function()
			return `<font color="{SENDER_COLOR}">{escapeRichText(sender.Name)}</font>{spacer}`
				.. escapeRichText(message())
		end,
		-- As wide as its longest line, so a short one sits in the middle.
		Size = function()
			const bounds = measure(sender.Name .. spacer .. message(), toastWidth())
			return UDim2.fromOffset(math.ceil(bounds.X) + 4, math.ceil(bounds.Y))
		end,
		AutomaticSize = Enum.AutomaticSize.None,

		isOwner and create("ImageLabel")({
			Name = "OwnerBadge",
			BackgroundTransparency = 1,
			Image = OWNER_BADGE_IMAGE,
			ImageRectOffset = OWNER_BADGE_OFFSET,
			ImageRectSize = OWNER_BADGE_RECT,
			ImageTransparency = hidden,
			Size = UDim2.fromOffset(BADGE_SIZE, BADGE_SIZE),
			Position = UDim2.fromOffset(nameWidth + BADGE_GAP, (lineHeight - BADGE_SIZE) / 2),
		}),
	}
end

--[[
	The toasts for InterfaceClientService:Notify: big colored text, nothing
	else. Announcements also show who sent them.
]]
function Module.notifications(): Instance
	const layout = NotificationsLayout :: any

	const toasts = values(function()
		return InterfaceClientService:GetNotifications()
	end, function(notification)
		-- Pops in and fades in, then shrinks and fades out.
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

		const props: { [any]: any } = {
			Name = notification.Kind,
			LayoutOrder = notification.Id,
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.fromScale(1, 0),
			FontFace = TOAST_FONT,
			TextSize = TOAST_TEXT_SIZE,
			TextWrapped = true,
			TextColor3 = TOAST_COLORS[notification.Kind],
			TextTransparency = hidden,
			Text = function()
				const count = InterfaceClientService:GetNotificationCount(notification.Id)
				return if count > 1 then `{notification.Text} (x{count})` else notification.Text
			end,

			create("UIStroke")({
				Thickness = 3,
				LineJoinMode = Enum.LineJoinMode.Round,
				Transparency = hidden,
			}),
			create("UIScale")({
				Scale = function()
					return TOAST_START_SCALE + (1 - TOAST_START_SCALE) * shown()
				end,
			}),
		}
		if notification.Kind == "Announcement" then
			props.TextSize = ANNOUNCEMENT_TEXT_SIZE
			if notification.Sender then
				for key, value in announcementToast(notification, notification.Sender, hidden) do
					if typeof(key) == "number" then
						table.insert(props, value)
					else
						props[key] = value
					end
				end
			end
		end
		return create("TextLabel")(props)
	end)

	return InterfaceLayout.screen({
		Layout = InterfaceLayout.withoutItems(layout, "Toasts"),
		DisplayOrder = NOTIFICATIONS_DISPLAY_ORDER,
		Bindings = {
			Toasts = {
				-- Just under the Home button, which sits under the top bar.
				Position = function()
					const top = InterfaceScreen.topbarHeight()
						+ HOME_GAP
						+ HudExtras.HomeSize.Y * InterfaceScreen.partScale()
						+ TOAST_GAP
					return UDim2.new(0.5, 0, 0, top)
				end,
				Size = function()
					return UDim2.fromOffset(toastWidth(), 0)
				end,
				AutomaticSize = Enum.AutomaticSize.Y,
				-- Room for the toasts' pop.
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
	const allBindings = bindings or {}
	const art: { [string]: string } = WINDOW_ART[name] or {}
	for path, image in art do
		const merged = table.clone(allBindings[path] or {})
		for key, value in InterfaceParts.image(image) do
			merged[key] = value
		end
		allBindings[path] = merged
	end
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = InterfaceClientService:IsWindowOpen(name),
		Close = closeWindow,
		DisplayOrder = WINDOW_DISPLAY_ORDER,
		Bindings = allBindings,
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
		ConfirmLayout,
		ThankYouLayout,
		ManagerRevealLayout,
		CapsuleRevealLayout,
		MutationRevealLayout,
		TutorialLayout,
		PlayerList.Layout,
		PlayerPopoverLayout,
		LuckTooltipLayout,
		HoverCardLayout,
		ShopStarterPackOwnedLayout,
	}
	for _, layout in WINDOWS do
		table.insert(layouts, layout)
	end
	const images = BrainrotCatalog.sheetImages()
	for _, list in { HudExtras.Images, ProfileWindow.Images } do
		for _, image in list do
			table.insert(images, image)
		end
	end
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
