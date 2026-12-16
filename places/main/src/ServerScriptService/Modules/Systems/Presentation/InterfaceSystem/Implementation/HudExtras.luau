--!strict

--[[
	HUD parts drawn in code rather than from a layout: the currency stack
	(cash and diamonds) and the Home button. Sizes are for a 1080 pixel tall
	screen; each part grows with InterfaceScreen.partScale.
]]

const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DrawnParts = require("./DrawnParts")
const Motion = require("../SystemPackage/Motion")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const LuckTooltipLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/LuckTooltip")

type Node = InterfaceLayout.Node

const create = Vide.create
const source = Vide.source

const ATLAS = DrawnParts.Atlas
const ATLAS_TILE = Vector2.new(128, 128)
const CASH_ICON_OFFSET = Vector2.new(0, 130)
const PLUS_OFFSET = Vector2.new(130, 130)
const DIAMOND_IMAGE = "rbxassetid://72345172148354"
const HOME_IMAGE = "rbxassetid://91139005551177"
const CLOVER_IMAGE = "rbxassetid://121359141726701"
-- Potion art by boost key, in the order the status row shows them.
const POTIONS = {
	{ Key = "Cash", Image = "rbxassetid://98202991422121" },
	{ Key = "Luck", Image = "rbxassetid://132117014950661" },
}
-- The luck card's rows, by the luck source each one shows.
const LUCK_ROWS: { [string]: string } = {
	Friends = "Friends",
	Rebirths = "Rebirth",
	Group = "Group",
	LuckPotion = "LuckPotion",
	["2xLuckPass"] = "DoubleLuckPass",
	ServerBoost = "ServerLuck",
	Title = "Title",
	Manager = "Manager",
}
const LUCK_CARD = "LuckTooltip/Card"
-- The design's motion: rows slide in from 16 px left, top to bottom, from
-- 0.1 s and 0.04 s apart.
const LUCK_ROW_ORDER = {
	"Friends",
	"Rebirths",
	"Group",
	"LuckPotion",
	"2xLuckPass",
	"ServerBoost",
	"Title",
	"Manager",
}
const ROW_SLIDE_FROM = Vector2.new(-16, 0)
const ROW_SLIDE_START = 0.1
const ROW_SLIDE_STEP = 0.04
-- Rows whose art the design draws running, and not running.
const ACTIVE_ROW = "Friends"
const INACTIVE_ROW = "2xLuckPass"

const FONT = DrawnParts.Font
const CASH_COLOR = Color3.fromRGB(91, 230, 91)
const DIAMOND_COLOR = Color3.fromRGB(95, 212, 255)
const OUTLINE_COLOR = DrawnParts.OutlineColor
-- The design pulses Home at 0.6 s, then every 2.2 s.
const HOME_PULSE_SIZE = 1.06
const HOME_PULSE_START = 0.6
const HOME_PULSE_EVERY = 2.2
const HOME_COLOR = Color3.fromRGB(70, 205, 80)
const HOME_EDGE_COLOR = Color3.fromRGB(20, 95, 35)
const LUCK_COLOR = Color3.fromRGB(124, 240, 124)
const INACTIVE_TINT = DrawnParts.InactiveTint

const CASH_ROW_HEIGHT = 80
const DIAMOND_ROW_HEIGHT = 64
const ROW_GAP = 8
const ICON_GAP = 10
const PLUS_SIZE = 56
const STATUS_HEIGHT = 112
const TILE_ICON_SIZE = 80
const TILE_TEXT_HEIGHT = 30
const TILE_TEXT_SIZE = 28

local Module = {}

Module.CurrenciesSize = Vector2.new(360, CASH_ROW_HEIGHT + ROW_GAP + DIAMOND_ROW_HEIGHT)
Module.HomeSize = Vector2.new(260, 86)
Module.StatusSize = Vector2.new(3 * TILE_ICON_SIZE + 2 * ICON_GAP, STATUS_HEIGHT)
-- Art drawn here, for the loading screen to fetch with the layouts' art.
Module.Images = { DIAMOND_IMAGE, HOME_IMAGE, CLOVER_IMAGE }
for _, potion in POTIONS do
	table.insert(Module.Images, potion.Image)
end

const formatMultiplier = DrawnParts.formatMultiplier
const popScale = DrawnParts.popScale
const outlined = DrawnParts.outlined
const icon = DrawnParts.icon
const row = DrawnParts.row
const button = DrawnParts.button

export type CurrenciesProps = {
	Cash: () -> number,
	Income: () -> number,
	Diamonds: () -> number,
	OpenCashShop: () -> (),
	Position: () -> UDim2,
}

--[[
	Cash with its income, and diamonds below, each number popping when it
	changes. The plus beside the cash opens the cash shop.
]]
function Module.currencies(props: CurrenciesProps): Frame
	const plus = button({
		LayoutOrder = 3,
		Size = UDim2.fromOffset(PLUS_SIZE, PLUS_SIZE),
	}, {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Image = ATLAS,
		ImageRectOffset = PLUS_OFFSET,
		ImageRectSize = ATLAS_TILE,
	}, {}, props.OpenCashShop)

	return create("Frame")({
		Name = "Currencies",
		BackgroundTransparency = 1,
		Position = props.Position,
		Size = UDim2.fromOffset(Module.CurrenciesSize.X, Module.CurrenciesSize.Y),
		create("UIScale")({ Scale = InterfaceScreen.partScale }),
		create("UIListLayout")({ Padding = UDim.new(0, ROW_GAP) }),

		row(CASH_ROW_HEIGHT, 1, {
			icon(ATLAS, CASH_ROW_HEIGHT, CASH_ICON_OFFSET),
			create("Frame")({
				BackgroundTransparency = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, CASH_ROW_HEIGHT),
				LayoutOrder = 2,
				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
				outlined({
					Size = UDim2.fromOffset(0, 52),
					Text = function()
						return InterfaceFormat.formatCash(props.Cash())
					end,
					TextColor3 = CASH_COLOR,
					TextSize = 52,
					LayoutOrder = 1,
					popScale(props.Cash),
				}),
				outlined({
					Size = UDim2.fromOffset(0, 24),
					Text = function()
						return InterfaceFormat.formatIncome(props.Income())
					end,
					TextSize = 22,
					LayoutOrder = 2,
				}),
			}),
			plus,
		}),
		row(DIAMOND_ROW_HEIGHT, 2, {
			icon(DIAMOND_IMAGE, DIAMOND_ROW_HEIGHT),
			outlined({
				Size = UDim2.fromOffset(0, 44),
				Text = function()
					-- The cash format without its "$".
					return string.sub(InterfaceFormat.formatCash(props.Diamonds()), 2)
				end,
				TextColor3 = DIAMOND_COLOR,
				TextSize = 44,
				LayoutOrder = 2,
				popScale(props.Diamonds),
			}),
		}),
	}) :: Frame
end

export type StatusProps = {
	-- Each luck source's multiplier, by source name.
	Luck: () -> { [string]: number },
	-- Seconds left by boost key.
	Boosts: () -> { [string]: number },
	OpenPotions: () -> (),
	Position: () -> UDim2,
}

-- The card that lists where the luck comes from.
local function luckCard(
	luck: () -> { [string]: number },
	total: () -> number,
	isShown: () -> boolean
)
	const card = InterfaceLayout.find(LuckTooltipLayout :: any, LUCK_CARD) :: InterfaceLayout.Node
	local function rowText(rowName: string, part: string): { [string]: any }
		return (
			InterfaceLayout.find(card, `Sources/{rowName}/Background/{part}`) :: InterfaceLayout.Node
		).Properties
	end
	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Name = "LuckCard",
			-- Above the status row, which sits in the bottom corner.
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromOffset(0, -10),
			Visible = isShown,
			ZIndex = 5,
		},
		Total = {
			Text = function()
				return `Total {formatMultiplier(total())}`
			end,
		},
	}
	for rowName, sourceName in LUCK_ROWS do
		local function multiplier(): number
			return luck()[sourceName] or 1
		end
		local function isActive(): boolean
			return multiplier() > 1
		end
		for _, part in { "Source", "Amount" } do
			const on = rowText(ACTIVE_ROW, part)
			const off = rowText(INACTIVE_ROW, part)
			bindings[`Sources/{rowName}/Background/{part}`] = {
				TextColor3 = function()
					return if isActive() then on.TextColor3 else off.TextColor3
				end,
			}
		end
		bindings[`Sources/{rowName}/Background/Amount`].Text = function()
			return string.format("+%gx", math.round((multiplier() - 1) * 100) / 100)
		end
		bindings[`Sources/{rowName}/Background/Icon`] = {
			ImageTransparency = function()
				return if isActive() then 0 else 0.5
			end,
		}
	end
	for index, rowName in LUCK_ROW_ORDER do
		Motion.offsetAt(
			bindings,
			card,
			`Sources/{rowName}/Background`,
			Motion.slide(isShown, ROW_SLIDE_FROM, ROW_SLIDE_START + ROW_SLIDE_STEP * (index - 1))
		)
	end
	return InterfaceLayout.render(card, bindings)
end

type TileProps = {
	Order: number,
	Image: string,
	Text: () -> string,
	TextColor: Color3,
	IsActive: () -> boolean,
	Activated: () -> (),
	-- Set while the mouse is over the tile.
	Hovered: ((boolean) -> ())?,
	-- The tile's text pops when this changes.
	Pop: (() -> any)?,
}

-- A picture with a value under it, grayed while it isn't active.
local function tile(props: TileProps): Instance
	const label = create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = FONT,
		Position = UDim2.fromOffset(-12, TILE_ICON_SIZE - 6),
		Size = UDim2.fromOffset(TILE_ICON_SIZE + 24, TILE_TEXT_HEIGHT),
		Text = props.Text,
		TextColor3 = props.TextColor,
		TextSize = TILE_TEXT_SIZE,
		create("UIStroke")({ Color = OUTLINE_COLOR, Thickness = 3 }),
		if props.Pop then popScale(props.Pop) else nil,
	})
	const holder = button({
		LayoutOrder = props.Order,
		Size = UDim2.fromOffset(TILE_ICON_SIZE, STATUS_HEIGHT),
	}, {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
	}, {
		{
			ClassName = "ImageLabel",
			Name = "Icon",
			Properties = {
				BackgroundTransparency = 1,
				Image = props.Image,
				ImageColor3 = function()
					return if props.IsActive() then Color3.new(1, 1, 1) else INACTIVE_TINT
				end,
				ImageTransparency = function()
					return if props.IsActive() then 0 else 0.35
				end,
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromOffset(TILE_ICON_SIZE, TILE_ICON_SIZE),
			},
			Children = {},
		},
	}, props.Activated)
	const tileButton = holder:FindFirstChild("Button") :: ImageButton
	label.Parent = tileButton
	const hovered = props.Hovered
	if hovered then
		tileButton.MouseEnter:Connect(function()
			if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
				hovered(true)
			end
		end)
		tileButton.MouseLeave:Connect(function()
			hovered(false)
		end)
	end
	return holder
end

--[[
	Luck and the potions, for the bottom left corner: the clover shows the
	total luck, and hovering or tapping it lists every luck source. Each potion shows its time left,
	grayed while it isn't running; tapping one opens the potions shop.
]]
function Module.status(props: StatusProps): Frame
	const total = function(): number
		local product = 1
		for _, multiplier in props.Luck() do
			product *= multiplier
		end
		return product
	end
	const isHovered = source(false)
	const isPinned = source(false)

	const children: { Instance } = {
		tile({
			Order = 1,
			Image = CLOVER_IMAGE,
			Text = function()
				return formatMultiplier(total())
			end,
			TextColor = LUCK_COLOR,
			IsActive = function()
				return true
			end,
			Activated = function()
				isPinned(not isPinned())
			end,
			Hovered = isHovered,
			Pop = total,
		}),
	}
	for index, potion in POTIONS do
		local function secondsLeft(): number
			return props.Boosts()[potion.Key] or 0
		end
		local function isRunning(): boolean
			return secondsLeft() > 0
		end
		table.insert(
			children,
			tile({
				Order = 1 + index,
				Image = potion.Image,
				Text = function()
					return if isRunning()
						then InterfaceFormat.formatTimeLeft(secondsLeft())
						else "--"
				end,
				TextColor = Color3.new(1, 1, 1),
				IsActive = isRunning,
				Activated = props.OpenPotions,
			})
		)
	end

	return create("Frame")({
		Name = "Status",
		AnchorPoint = Vector2.new(0, 1),
		-- The luck card opens over the currencies above.
		ZIndex = 5,
		BackgroundTransparency = 1,
		Position = props.Position,
		Size = UDim2.fromOffset(Module.StatusSize.X, Module.StatusSize.Y),
		create("UIScale")({ Scale = InterfaceScreen.partScale }),
		row(STATUS_HEIGHT, 1, children),
		luckCard(props.Luck, total, function()
			return isHovered() or isPinned()
		end),
	}) :: Frame
end

export type HomeProps = {
	Activated: () -> (),
	Position: () -> UDim2,
}

--[[
	The big green button that takes the player back to their plot.
]]
function Module.home(props: HomeProps): Frame
	const pulse = Motion.pulse(function()
		return true
	end, HOME_PULSE_SIZE, HOME_PULSE_START, HOME_PULSE_EVERY)
	const holder = button({
		AnchorPoint = Vector2.new(0.5, 0),
		Name = "Home",
		Position = props.Position,
		Size = UDim2.fromOffset(Module.HomeSize.X, Module.HomeSize.Y),
		create("UIScale")({
			Scale = function()
				return InterfaceScreen.partScale() * pulse()
			end,
		}),
	}, {
		AutoButtonColor = false,
		BackgroundColor3 = HOME_COLOR,
		BackgroundTransparency = 0,
	}, {
		{
			ClassName = "UICorner",
			Name = "UICorner",
			Properties = { CornerRadius = UDim.new(0, 22) },
			Children = {},
		},
		{
			ClassName = "UIStroke",
			Name = "UIStroke",
			Properties = {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = HOME_EDGE_COLOR,
				Thickness = 4,
			},
			Children = {},
		},
		{
			ClassName = "UIGradient",
			Name = "UIGradient",
			Properties = {
				Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)),
				Rotation = 90,
			},
			Children = {},
		},
		{
			ClassName = "ImageLabel",
			Name = "Icon",
			Properties = {
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				Image = HOME_IMAGE,
				Position = UDim2.new(0, 14, 0.5, 0),
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromOffset(70, 70),
			},
			Children = {},
		},
		{
			ClassName = "TextLabel",
			Name = "Label",
			Properties = {
				BackgroundTransparency = 1,
				FontFace = FONT,
				Position = UDim2.fromOffset(90, 0),
				Size = UDim2.new(1, -100, 1, 0),
				Text = "HOME",
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = 40,
			},
			Children = {
				{
					ClassName = "UIStroke",
					Name = "UIStroke",
					Properties = { Color = OUTLINE_COLOR, Thickness = 3 },
					Children = {},
				},
			},
		},
	}, props.Activated)
	return holder :: Frame
end

return Module
