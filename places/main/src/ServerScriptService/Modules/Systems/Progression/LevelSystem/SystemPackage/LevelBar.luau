--!strict

--[[
	The level bar: "Lv N" above its left end, experience above its right end,
	and a fill that grows to the experience earned. Sized in design pixels, so
	it scales with whatever holds it.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const create = Vide.create
const spring = Vide.spring

export type Props = {
	Level: () -> number,
	Experience: () -> number,
	-- Experience the current level needs.
	Required: () -> number,
	Position: UDim2,
	AnchorPoint: Vector2,
}

const WIDTH = 650
const TEXT_HEIGHT = 38
const BAR_TOP = 42
const BAR_HEIGHT = 18
const FILL_INSET = 2
const FILL_PERIOD = 0.4
const TRACK_COLOR = Color3.fromRGB(30, 22, 48)
const FILL_COLOR = Color3.fromRGB(95, 220, 255)
const FONT = Font.new(
	"rbxasset://fonts/families/GothamSSm.json",
	Enum.FontWeight.Heavy,
	Enum.FontStyle.Normal
)

-- Design pixels from the hotbar's bottom to the bar's bottom.
local Module = {
	Height = BAR_TOP + BAR_HEIGHT,
}

local function label(props: {
	Name: string,
	Text: () -> string,
	TextSize: number,
	Alignment: Enum.TextXAlignment,
}): TextLabel
	return create("TextLabel")({
		Name = props.Name,
		BackgroundTransparency = 1,
		FontFace = FONT,
		Size = UDim2.new(0.5, 0, 0, TEXT_HEIGHT),
		Position = if props.Alignment == Enum.TextXAlignment.Right
			then UDim2.fromScale(0.5, 0)
			else UDim2.fromScale(0, 0),
		Text = props.Text,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = props.TextSize,
		TextXAlignment = props.Alignment,
		TextYAlignment = Enum.TextYAlignment.Bottom,

		create("UIStroke")({ Thickness = 3, Color = Color3.new(0, 0, 0) }),
	}) :: TextLabel
end

function Module.build(props: Props): Frame
	const share = spring(function()
		const required = props.Required()
		return if required > 0 then math.clamp(props.Experience() / required, 0, 1) else 0
	end, FILL_PERIOD)

	return create("Frame")({
		Name = "LevelBar",
		AnchorPoint = props.AnchorPoint,
		BackgroundTransparency = 1,
		Position = props.Position,
		Size = UDim2.fromOffset(WIDTH, Module.Height),

		label({
			Name = "Level",
			Text = function()
				return `Lv {props.Level()}`
			end,
			TextSize = 32,
			Alignment = Enum.TextXAlignment.Left,
		}),
		label({
			Name = "Experience",
			Text = function()
				return `{math.floor(props.Experience())} / {props.Required()}`
			end,
			TextSize = 24,
			Alignment = Enum.TextXAlignment.Right,
		}),
		create("Frame")({
			Name = "Track",
			BackgroundColor3 = TRACK_COLOR,
			Position = UDim2.fromOffset(0, BAR_TOP),
			Size = UDim2.new(1, 0, 0, BAR_HEIGHT),

			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Thickness = 2, Color = Color3.new(0, 0, 0) }),
			create("Frame")({
				Name = "Fill",
				BackgroundColor3 = FILL_COLOR,
				Position = UDim2.fromOffset(FILL_INSET, FILL_INSET),
				-- Narrower than it is tall, the round ends overlap.
				Size = function()
					const inner = WIDTH - 2 * FILL_INSET
					const height = BAR_HEIGHT - 2 * FILL_INSET
					return UDim2.fromOffset(math.max(inner * share(), height), height)
				end,
				Visible = function()
					return share() > 0.001
				end,

				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
		}),
	}) :: Frame
end

return Module
