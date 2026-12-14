--!strict

--[[
	The label above every held brainrot, with its mutation, name, rarity and
	worth. It uses the BrainrotLabel design.
]]

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BrainrotLabelLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/World/BrainrotLabel")
const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)
const InterfaceLayout = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceLayout"
)
const InterfaceScreen = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceScreen"
)

const InventorySharedService = require("../SystemPackage/InventorySharedService")
const HeldBrainrot = require("@game/ServerScriptService/Modules/Utilities/HeldBrainrot")

const create = Vide.create
const source = Vide.source

const CENTER = Vector2.new(0.5, 0.5)
-- Studs between the brainrot's top and the label.
const LABEL_GAP = 0.2
-- The camera looks this much higher, in studs, while the player holds
-- something. Without it their own label is behind the cash plate.
const CAMERA_LIFT = 1.75
const CAMERA_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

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

local function label(base: BasePart): Instance?
	const key = base:GetAttribute(HeldBrainrot.KeyAttribute) :: string?
	const entry = BrainrotCatalog.getEntry(key or "")
	if not key or not entry then
		return nil
	end
	const height = (base:GetAttribute(HeldBrainrot.HeightAttribute) or 0) :: number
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
	})
end

local function liftCamera()
	const player = Players.LocalPlayer
	const character = player.Character
	const humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		const isHolding = player:GetAttribute(InventorySharedService.HeldAttribute) ~= nil
		TweenService:Create(humanoid, CAMERA_TWEEN, {
			CameraOffset = Vector3.new(0, if isHolding then CAMERA_LIFT else 0, 0),
		}):Play()
	end
end

function Module:Start()
	Players.LocalPlayer
		:GetAttributeChangedSignal(InventorySharedService.HeldAttribute)
		:Connect(liftCamera)

	const held = source({} :: { BasePart })
	CollectionService:GetInstanceAddedSignal(HeldBrainrot.Tag):Connect(function(base: Instance)
		const bases = table.clone(held())
		table.insert(bases, base :: BasePart)
		held(bases)
	end)
	CollectionService:GetInstanceRemovedSignal(HeldBrainrot.Tag):Connect(function(base: Instance)
		const bases = table.clone(held())
		const index = table.find(bases, base :: BasePart)
		if index then
			table.remove(bases, index)
			held(bases)
		end
	end)
	held(CollectionService:GetTagged(HeldBrainrot.Tag) :: any)

	task.spawn(function()
		const playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		Vide.mount(function()
			return create("Folder")({
				Name = "HeldLabels",

				Vide.values(held, function(base: BasePart)
					return label(base) or create("Folder")({})
				end),
			})
		end, playerGui)
	end)
end

return Module
