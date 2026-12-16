--!strict

--[[
	HUD parts drawn in code rather than from a layout: the currency stack
	(cash and diamonds) and the Home button. Sizes are for a 1080 pixel tall
	screen; each part grows with InterfaceScreen.partScale.
]]

const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

type Node = InterfaceLayout.Node

const create = Vide.create
const effect = Vide.effect
const indexes = Vide.indexes
const source = Vide.source

const ATLAS = "rbxassetid://136487131119989"
const CASH_ICON_OFFSET = Vector2.new(0, 130)
const PLUS_OFFSET = Vector2.new(130, 130)
const ATLAS_TILE = Vector2.new(128, 128)
const DIAMOND_IMAGE = "rbxassetid://72345172148354"
const HOME_IMAGE = "rbxassetid://91139005551177"
const CLOVER_IMAGE = "rbxassetid://121359141726701"
-- Potion art by boost key, in the order the status row shows them.
const POTIONS = {
	{ Key = "Cash", Image = "rbxassetid://98202991422121" },
	{ Key = "Luck", Image = "rbxassetid://132117014950661" },
}
-- How each luck source reads on the luck card, with its icon.
const LUCK_SOURCES: { [string]: { Label: string, Image: string } } = {
	Friends = { Label = "Friends", Image = "rbxassetid://96522576254333" },
	Rebirth = { Label = "Rebirths", Image = "rbxassetid://116488894039219" },
	Group = { Label = "Group", Image = "rbxassetid://120996839104116" },
	LuckPotion = { Label = "Luck Potion", Image = "rbxassetid://97082173128680" },
	DoubleLuckPass = { Label = "2x Luck Pass", Image = "rbxassetid://137220019273956" },
	ServerLuck = { Label = "Server Boost", Image = "rbxassetid://105206658929350" },
	ServerMutationLuck = { Label = "Server Mutation Boost", Image = "rbxassetid://105206658929350" },
	Title = { Label = "Title", Image = "rbxassetid://113302420009982" },
	Manager = { Label = "Best Manager", Image = "rbxassetid://97528475025798" },
}
const OTHER_SOURCE_IMAGE = CLOVER_IMAGE

const FONT = Font.new(
	"rbxasset://fonts/families/GothamSSm.json",
	Enum.FontWeight.Heavy,
	Enum.FontStyle.Normal
)
const CASH_COLOR = Color3.fromRGB(91, 230, 91)
const DIAMOND_COLOR = Color3.fromRGB(95, 212, 255)
const OUTLINE_COLOR = Color3.fromRGB(20, 14, 30)
const HOME_COLOR = Color3.fromRGB(70, 205, 80)
const HOME_EDGE_COLOR = Color3.fromRGB(20, 95, 35)
const LUCK_COLOR = Color3.fromRGB(124, 240, 124)
const TOTAL_COLOR = Color3.fromRGB(255, 210, 78)
const CARD_COLOR = Color3.fromRGB(30, 22, 48)
const INACTIVE_TINT = Color3.fromRGB(120, 120, 120)

const CASH_ROW_HEIGHT = 80
const DIAMOND_ROW_HEIGHT = 64
const ROW_GAP = 8
const ICON_GAP = 10
const PLUS_SIZE = 56
const STATUS_HEIGHT = 112
const TILE_ICON_SIZE = 80
const TILE_TEXT_HEIGHT = 30
const TILE_TEXT_SIZE = 28
const CARD_ICON_SIZE = 40

-- A changed number grows to this, then settles back.
const POP_SCALE = 1.2
const POP_IN = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const POP_OUT = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local Module = {}

Module.CurrenciesSize = Vector2.new(360, CASH_ROW_HEIGHT + ROW_GAP + DIAMOND_ROW_HEIGHT)
Module.HomeSize = Vector2.new(260, 86)
Module.StatusSize = Vector2.new(3 * TILE_ICON_SIZE + 2 * ICON_GAP, STATUS_HEIGHT)
-- Art drawn here, for the loading screen to fetch with the layouts' art.
Module.Images = { DIAMOND_IMAGE, HOME_IMAGE, CLOVER_IMAGE, OTHER_SOURCE_IMAGE }
for _, potion in POTIONS do
	table.insert(Module.Images, potion.Image)
end
for _, luckSource in LUCK_SOURCES do
	if not table.find(Module.Images, luckSource.Image) then
		table.insert(Module.Images, luckSource.Image)
	end
end

-- "x2.25": two decimals at most, no trailing zeros.
local function formatMultiplier(multiplier: number): string
	const text = string.format("%.2f", multiplier):gsub("%.?0+$", "")
	return `x{text}`
end

-- A UIScale that pops whenever value() changes, after its first value.
local function popScale(value: () -> any): UIScale
	const scale = create("UIScale")({}) :: UIScale
	local isFirst = true
	effect(function()
		value()
		if isFirst then
			isFirst = false
			return
		end
		const grow = TweenService:Create(scale, POP_IN, { Scale = POP_SCALE })
		grow.Completed:Once(function()
			TweenService:Create(scale, POP_OUT, { Scale = 1 }):Play()
		end)
		grow:Play()
	end)
	return scale
end

local function outlined(props: { [any]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.FontFace = FONT
	props.AutomaticSize = Enum.AutomaticSize.X
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	table.insert(props, create("UIStroke")({ Thickness = 3, Color = OUTLINE_COLOR }))
	return create("TextLabel")(props) :: TextLabel
end

local function icon(image: string | () -> string, size: number, offset: Vector2?): ImageLabel
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		Image = image,
		ImageRectOffset = offset or Vector2.zero,
		ImageRectSize = if offset then ATLAS_TILE else Vector2.zero,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = 1,
	}) :: ImageLabel
end

local function row(height: number, order: number, children: { Instance }): Frame
	const props: { [any]: any } = {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, height),
		LayoutOrder = order,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, ICON_GAP),
		}),
	}
	for _, child in children do
		table.insert(props, child)
	end
	return create("Frame")(props) :: Frame
end

-- An animated button from a layout node, so it sounds and moves like the rest.
local function button(
	holder: { [any]: any },
	design: { [string]: any },
	children: { Node },
	activated: () -> ()
): Instance
	const properties = table.clone(design)
	properties.Size = UDim2.fromScale(1, 1)
	const holderProperties = table.clone(holder)
	holderProperties.BackgroundTransparency = 1
	return InterfaceLayout.render({
		ClassName = "Frame",
		Name = holder.Name or "Holder",
		Properties = holderProperties,
		Children = {
			{
				ClassName = "ImageButton",
				Name = "Button",
				Properties = properties,
				Children = children,
			},
		},
	}, { Button = { Activated = activated } })
end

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

type LuckRow = { Name: string, Multiplier: number }

-- The card that lists where the luck comes from.
local function luckCard(rows: () -> { LuckRow }, total: () -> number, isShown: () -> boolean)
	local function line(
		order: number,
		image: (string | () -> string)?,
		children: { Instance }
	): Frame
		const props: { Instance } = {}
		if image then
			table.insert(props, icon(image, CARD_ICON_SIZE))
		end
		for _, child in children do
			table.insert(props, child)
		end
		return row(CARD_ICON_SIZE, order, props)
	end

	return create("Frame")({
		Name = "LuckCard",
		-- Above the status row, which sits in the bottom corner.
		AnchorPoint = Vector2.new(0, 1),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = CARD_COLOR,
		Position = UDim2.fromOffset(0, -10),
		Visible = isShown,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 16) }),
		create("UIStroke")({
			Color = Color3.fromRGB(255, 255, 255),
			Thickness = 2,
			Transparency = 0.6,
		}),
		create("UIPadding")({
			PaddingBottom = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
			PaddingTop = UDim.new(0, 12),
		}),
		create("UIListLayout")({ Padding = UDim.new(0, 6) }),

		line(0, nil, {
			outlined({
				Size = UDim2.fromOffset(0, 34),
				Text = "Your Luck",
				TextSize = 30,
				LayoutOrder = 2,
			}),
		}),
		indexes(rows, function(luckRow: () -> LuckRow, index: number)
			return line(index, function()
				const shown = LUCK_SOURCES[luckRow().Name]
				return if shown then shown.Image else OTHER_SOURCE_IMAGE
			end, {
				outlined({
					Size = UDim2.fromOffset(0, CARD_ICON_SIZE),
					Text = function()
						const named = LUCK_SOURCES[luckRow().Name]
						return if named then named.Label else luckRow().Name
					end,
					TextColor3 = function()
						return if luckRow().Multiplier > 1
							then Color3.new(1, 1, 1)
							else INACTIVE_TINT
					end,
					TextSize = 24,
					LayoutOrder = 2,
				}),
				outlined({
					Size = UDim2.fromOffset(0, CARD_ICON_SIZE),
					Text = function()
						return formatMultiplier(luckRow().Multiplier)
					end,
					TextColor3 = function()
						return if luckRow().Multiplier > 1 then LUCK_COLOR else INACTIVE_TINT
					end,
					TextSize = 24,
					LayoutOrder = 3,
				}),
			})
		end),
		line(1000, nil, {
			outlined({
				Size = UDim2.fromOffset(0, CARD_ICON_SIZE),
				Text = function()
					return `Total {formatMultiplier(total())}`
				end,
				TextColor3 = TOTAL_COLOR,
				TextSize = 28,
				LayoutOrder = 2,
			}),
		}),
	})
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
	const rows = function(): { LuckRow }
		const list = {}
		for name, multiplier in props.Luck() do
			table.insert(list, { Name = name, Multiplier = multiplier })
		end
		table.sort(list, function(a: LuckRow, b: LuckRow)
			if a.Multiplier ~= b.Multiplier then
				return a.Multiplier > b.Multiplier
			end
			return a.Name < b.Name
		end)
		return list
	end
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
		luckCard(rows, total, function()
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
	const holder = button({
		AnchorPoint = Vector2.new(0.5, 0),
		Name = "Home",
		Position = props.Position,
		Size = UDim2.fromOffset(Module.HomeSize.X, Module.HomeSize.Y),
		create("UIScale")({ Scale = InterfaceScreen.partScale }),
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
