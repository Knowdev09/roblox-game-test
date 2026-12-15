--!strict

--[[
	HUD parts drawn in code rather than from a layout: the currency stack
	(cash and diamonds) and the Home button. Sizes are for a 1080 pixel tall
	screen; each part grows with InterfaceScreen.partScale.
]]

const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

type Node = InterfaceLayout.Node

const create = Vide.create
const effect = Vide.effect

const ATLAS = "rbxassetid://136487131119989"
const CASH_ICON_OFFSET = Vector2.new(0, 130)
const PLUS_OFFSET = Vector2.new(130, 130)
const ATLAS_TILE = Vector2.new(128, 128)
const DIAMOND_IMAGE = "rbxassetid://72345172148354"
const HOME_IMAGE = "rbxassetid://91139005551177"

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

const CASH_ROW_HEIGHT = 80
const DIAMOND_ROW_HEIGHT = 64
const ROW_GAP = 8
const ICON_GAP = 10
const PLUS_SIZE = 56

-- A changed number grows to this, then settles back.
const POP_SCALE = 1.2
const POP_IN = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const POP_OUT = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local Module = {}

Module.CurrenciesSize = Vector2.new(360, CASH_ROW_HEIGHT + ROW_GAP + DIAMOND_ROW_HEIGHT)
Module.HomeSize = Vector2.new(260, 86)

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

local function icon(image: string, size: number, offset: Vector2?): ImageLabel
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
