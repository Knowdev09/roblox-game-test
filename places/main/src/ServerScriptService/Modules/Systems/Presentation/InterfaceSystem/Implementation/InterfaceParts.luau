--!strict

--[[
	Pieces the window bindings share: finding design parts, and looks the
	designs draw in one place and other windows need too.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")

const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

const changed = Vide.changed
const create = Vide.create
const source = Vide.source

type Node = InterfaceLayout.Node

local Module = {}

-- Colors of a brainrot's name, from the vault's Index note.
Module.RarityColors = {
	Common = Color3.fromRGB(217, 217, 217),
	Uncommon = Color3.fromRGB(91, 230, 91),
	Rare = Color3.fromRGB(59, 164, 255),
	Epic = Color3.fromRGB(215, 63, 226),
	Legendary = Color3.fromRGB(243, 239, 16),
	-- White, so the rainbow gradient shows its own colors.
	Mythic = Color3.new(1, 1, 1),
	Secret = Color3.fromRGB(255, 80, 80),
} :: { [string]: Color3 }
Module.MythicGradient = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(100, 235, 110)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 110, 255)),
})

--[[
	The design part at a path. Errors when the design has none there.
]]
function Module.nodeAt(layout: Node, path: string): Node
	const node = InterfaceLayout.find(layout, path)
	if not node then
		error(`Layout {layout.Name} has no part at "{path}"`)
	end
	return node
end

--[[
	Properties that draw a colored button gray while isGray(), for buttons
	whose design has no disabled look: the Titles design's gray button,
	stretched by its middle.
]]
function Module.grayWhen(design: { [string]: any }, isGray: () -> boolean): { [any]: any }
	const gray = Module.nodeAt(
		TitlesLayout :: any,
		"Titles/Window/List/Title1/Background/Equip/Button"
	).Properties
	const graySize = gray.ImageRectSize :: Vector2
	const designSlice = design.SliceCenter or Rect.new(0, 0, 0, 0)
	const graySlice = Rect.new(16, 16, graySize.X - 16, graySize.Y - 16)
	local function pick(whenGray: any, otherwise: any): () -> any
		return function()
			return if isGray() then whenGray else otherwise
		end
	end
	return {
		Image = pick(gray.Image, design.Image),
		ImageRectOffset = pick(gray.ImageRectOffset, design.ImageRectOffset or Vector2.zero),
		ImageRectSize = pick(graySize, design.ImageRectSize or Vector2.zero),
		ScaleType = pick(Enum.ScaleType.Slice, design.ScaleType or Enum.ScaleType.Stretch),
		SliceCenter = pick(graySlice, designSlice),
	}
end

--[[
	Properties that shrink a label's text until it fits its box, for names of
	any length. It never grows past the design's size.
]]
function Module.fitText(design: Node): { [any]: any }
	const textSize = design.Properties.TextSize :: number
	const height = (design.Properties.Size :: UDim2).Y.Offset
	-- A UIScale grows text but not this limit, which is in real pixels.
	const limit = source(textSize)
	return {
		TextScaled = true,
		changed("AbsoluteSize", function(size: Vector2)
			if height > 0 and size.Y > 0 then
				limit(textSize * size.Y / height)
			end
		end),
		create("UITextSizeConstraint")({ MaxTextSize = limit }),
	}
end

--[[
	fitText for a brainrot's name, in the color of its rarity().
]]
function Module.fitName(design: Node, rarity: () -> string?): { [any]: any }
	const name = Module.fitText(design)
	name.TextColor3 = function()
		const current = rarity()
		return if current then Module.RarityColors[current] else design.Properties.TextColor3
	end
	table.insert(
		name,
		create("UIGradient")({
			Color = Module.MythicGradient,
			Enabled = function()
				return rarity() == "Mythic"
			end,
		})
	)
	return name
end

return Module
