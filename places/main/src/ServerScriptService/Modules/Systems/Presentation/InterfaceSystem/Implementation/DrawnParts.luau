--!strict

--[[
	Pieces for UI drawn in code rather than from a layout: outlined text,
	icons, rows, panels and animated buttons. Call them inside a vide scope.
]]

const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")

type Node = InterfaceLayout.Node

const create = Vide.create
const effect = Vide.effect

const ATLAS_TILE = Vector2.new(128, 128)
const ROW_GAP = 10

-- A changed number grows to this, then settles back.
const POP_SCALE = 1.2
const POP_IN = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const POP_OUT = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local Module = {}

Module.Atlas = "rbxassetid://136487131119989"
Module.Font = Font.new(
	"rbxasset://fonts/families/GothamSSm.json",
	Enum.FontWeight.Heavy,
	Enum.FontStyle.Normal
)
Module.OutlineColor = Color3.fromRGB(20, 14, 30)
Module.PanelColor = Color3.fromRGB(30, 22, 48)
Module.InactiveTint = Color3.fromRGB(120, 120, 120)

--[[
	"x2.25": two decimals at most, no trailing zeros.
]]
function Module.formatMultiplier(multiplier: number): string
	const text = string.format("%.2f", multiplier):gsub("%.?0+$", "")
	return `x{text}`
end

--[[
	A UIScale that pops whenever value() changes, after its first value.
]]
function Module.popScale(value: () -> any): UIScale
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

--[[
	White text with a dark outline, as wide as its text. props are vide
	properties; TextColor3 defaults to white.
]]
function Module.outlined(props: { [any]: any }): TextLabel
	props.BackgroundTransparency = 1
	props.FontFace = Module.Font
	props.AutomaticSize = props.AutomaticSize or Enum.AutomaticSize.X
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	table.insert(props, create("UIStroke")({ Thickness = 3, Color = Module.OutlineColor }))
	return create("TextLabel")(props) :: TextLabel
end

--[[
	A square picture: a whole image, or one tile of the HUD atlas at offset.
]]
function Module.icon(
	image: string | () -> string,
	size: number,
	offset: Vector2?,
	rectSize: Vector2?
): ImageLabel
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		Image = image,
		ImageRectOffset = offset or Vector2.zero,
		ImageRectSize = if offset then rectSize or ATLAS_TILE else Vector2.zero,
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = 1,
	}) :: ImageLabel
end

--[[
	Children side by side, vertically centered, as wide as they are.
]]
function Module.row(height: number, order: number, children: { Instance }): Frame
	const props: { [any]: any } = {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, height),
		LayoutOrder = order,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, ROW_GAP),
		}),
	}
	for _, child in children do
		table.insert(props, child)
	end
	return create("Frame")(props) :: Frame
end

--[[
	A rounded dark panel with a faint white edge. props are vide properties
	and children for the panel.
]]
function Module.panel(props: { [any]: any }): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or Module.PanelColor
	table.insert(props, create("UICorner")({ CornerRadius = UDim.new(0, 16) }))
	table.insert(
		props,
		create("UIStroke")({
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = props.EdgeColor or Color3.new(1, 1, 1),
			Thickness = 2,
			Transparency = if props.EdgeColor then 0 else 0.6,
		})
	)
	props.EdgeColor = nil
	return create("Frame")(props) :: Frame
end

--[[
	An animated button from a layout node, so it sounds and moves like the
	layouts' buttons. holder holds the outer frame's properties (its size and
	place), design the button's, and children its contents as layout nodes.
]]
function Module.button(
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

--[[
	The layout nodes of a rounded, colored button face with a centered label,
	for Module.button's children.
]]
function Module.labelFace(text: string | () -> string, textSize: number): { Node }
	return {
		{
			ClassName = "UICorner",
			Name = "UICorner",
			Properties = { CornerRadius = UDim.new(0, 14) },
			Children = {},
		},
		{
			ClassName = "UIStroke",
			Name = "UIStroke",
			Properties = {
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Module.OutlineColor,
				Thickness = 3,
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
			ClassName = "TextLabel",
			Name = "Label",
			Properties = {
				BackgroundTransparency = 1,
				FontFace = Module.Font,
				Size = UDim2.fromScale(1, 1),
				Text = text,
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = textSize,
			},
			Children = {
				{
					ClassName = "UIStroke",
					Name = "UIStroke",
					Properties = { Color = Module.OutlineColor, Thickness = 3 },
					Children = {},
				},
			},
		},
	}
end

return Module
