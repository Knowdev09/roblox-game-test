--!strict

--[[
	The label over a brainrot in the world, with its mutation, name, rarity and
	worth, from the BrainrotLabel design. Build it inside a Vide scope.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BrainrotLabelLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/World/BrainrotLabel")

const InterfaceFormat = require("./InterfaceFormat")
const InterfaceLayout = require("./InterfaceLayout")
const InterfaceScreen = require("./InterfaceScreen")

const create = Vide.create

const CENTER = Vector2.new(0.5, 0.5)
-- Studs between the brainrot's top and the label.
const LABEL_GAP = 0.2
const RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(217, 217, 217),
	Uncommon = Color3.fromRGB(91, 230, 91),
	Rare = Color3.fromRGB(70, 160, 255),
	Epic = Color3.fromRGB(214, 77, 255),
	Legendary = Color3.fromRGB(255, 230, 0),
	Mythic = Color3.fromRGB(255, 92, 138),
}
-- Top and bottom of the mutation's text. Gold keeps the design's colors.
const MUTATION_COLORS: { [string]: ColorSequence? } = {
	Normal = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 205, 215)),
	Diamond = ColorSequence.new(Color3.fromRGB(214, 247, 255), Color3.fromRGB(70, 190, 255)),
}

local Module = {}

--[[
	A label over the base, height studs tall, for the brainrot with this entry
	key. Nil for an unknown key.
]]
function Module.build(base: BasePart, key: string, height: number): BillboardGui?
	const entry = BrainrotCatalog.getEntry(key)
	if not entry then
		return nil
	end
	const layout = BrainrotLabelLayout :: any
	const size = layout.Properties.Size :: UDim2
	const parts = {}
	for _, node in layout.Children do
		const bindings: InterfaceLayout.Bindings = {}
		if node.Name == "Mutation" then
			bindings[""] = { Text = string.upper(entry.Mutation) }
			const colors = MUTATION_COLORS[entry.Mutation]
			if colors then
				bindings.UIGradient = { Color = colors }
				bindings.UIStroke = { Color = Color3.new(0, 0, 0) }
			end
		elseif node.Name == "Name" then
			bindings[""] = { Text = entry.Name }
		elseif node.Name == "Rarity" then
			bindings[""] = { Text = entry.Rarity, TextColor3 = RARITY_COLORS[entry.Rarity] }
		elseif node.Name == "Price" then
			bindings[""] = { Text = InterfaceFormat.formatWorth(BrainrotCatalog.worth(key)) }
		end
		table.insert(parts, InterfaceLayout.render(node, bindings))
	end
	return create("BillboardGui")({
		Name = entry.Name,
		Adornee = base,
		MaxDistance = layout.Properties.MaxDistance,
		Size = function()
			const scale = InterfaceScreen.partScale()
			return UDim2.fromOffset(size.X.Offset * scale, size.Y.Offset * scale)
		end,
		-- Its bottom edge sits above the brainrot, so it never covers it.
		SizeOffset = Vector2.new(0, 0.5),
		StudsOffsetWorldSpace = Vector3.new(0, height + LABEL_GAP, 0),

		create("Frame")({
			Name = "Label",
			AnchorPoint = CENTER,
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,

			create("UIScale")({ Scale = InterfaceScreen.partScale }),
			parts,
		}),
	}) :: BillboardGui
end

return Module
