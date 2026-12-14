--!strict

--[[
	The tag above each player: headshot, equipped title, display name and
	@username. The title and name use the OverheadTag design's text.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceLayout"
)
const InterfaceScreen = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceScreen"
)
const MarketplaceSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceSharedService"
)
const InventorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventorySharedService"
)
const TitleSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleSharedService"
)

const BrainrotLabelLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/World/BrainrotLabel")
const OverheadTagLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/World/OverheadTag")

const OverheadTagClientService = require("../SystemPackage/OverheadTagClientService")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source

type Node = InterfaceLayout.Node

-- Fits a 20 letter name, the longest Roblox allows, beside the headshot.
const TAG_SIZE = Vector2.new(540, 92)
const HEADSHOT_SIZE = 76
const HEADSHOT_GAP = 10
const USERNAME_HEIGHT = 22
const USERNAME_TEXT_SIZE = 19
const USERNAME_COLOR = Color3.fromRGB(175, 180, 190)
const NAME_COLOR = Color3.fromRGB(255, 255, 255)
const VIP_NAME_COLOR = Color3.fromRGB(255, 200, 40)
const HEADSHOT_BACKGROUND = Color3.fromRGB(45, 50, 62)
-- Studs from the middle of the head to the bottom of the tag.
const HEAD_OFFSET = 1.1
-- The label of a held item goes between it and the tag, so the tag moves up by
-- the label's height. SizeOffset counts in heights of the tag.
const LABEL_GAP = 8
const LABEL_HEIGHT = (((BrainrotLabelLayout :: any).Properties.Size :: UDim2).Y.Offset + LABEL_GAP)
	/ TAG_SIZE.Y

local Module = {}

local function attributeOf(player: Player, name: string): () -> any
	const value = source(player:GetAttribute(name) :: any)
	cleanup(player:GetAttributeChangedSignal(name):Connect(function()
		value(player:GetAttribute(name))
	end))
	return value
end

local function buildTag(player: Player, head: () -> BasePart?): BillboardGui
	const design = OverheadTagLayout :: any
	const titleNode = InterfaceLayout.find(design, "Title") :: Node
	const nameNode = InterfaceLayout.find(design, "PlayerName") :: Node
	const title = attributeOf(player, TitleSharedService.EQUIPPED_ATTRIBUTE)
	const heldTop = attributeOf(player, InventorySharedService.HeldTopAttribute)
	const isVip = attributeOf(player, MarketplaceSharedService.PASS_ATTRIBUTE_PREFIX .. "VIP")

	-- A label as wide as its text, so the whole tag stays centered.
	local function textLine(node: Node, height: number, properties: { [any]: any }): Instance
		properties.AutomaticSize = Enum.AutomaticSize.X
		properties.Size = UDim2.fromOffset(0, height)
		return InterfaceLayout.render(node, { [""] = properties })
	end
	local function designHeight(node: Node): number
		return (node.Properties.Size :: UDim2).Y.Offset
	end

	return create("BillboardGui")({
		Name = player.Name,
		Adornee = head,
		MaxDistance = design.Properties.MaxDistance,
		Size = function()
			const scale = InterfaceScreen.partScale()
			return UDim2.fromOffset(TAG_SIZE.X * scale, TAG_SIZE.Y * scale)
		end,
		-- The tag's bottom edge, not its middle, sits above the head, so it
		-- never covers the face from far away.
		SizeOffset = function()
			return Vector2.new(0, if heldTop() then 0.5 + LABEL_HEIGHT else 0.5)
		end,
		StudsOffsetWorldSpace = function()
			return Vector3.new(0, math.max(heldTop() or 0, HEAD_OFFSET), 0)
		end,

		create("Frame")({
			Name = "Tag",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(TAG_SIZE.X, TAG_SIZE.Y),

			create("UIScale")({ Scale = InterfaceScreen.partScale }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				Padding = UDim.new(0, HEADSHOT_GAP),
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
			create("ImageLabel")({
				Name = "Headshot",
				BackgroundColor3 = HEADSHOT_BACKGROUND,
				Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
				LayoutOrder = 1,
				Size = UDim2.fromOffset(HEADSHOT_SIZE, HEADSHOT_SIZE),

				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({ Thickness = 3 }),
			}),
			create("Frame")({
				Name = "Text",
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 1,
				LayoutOrder = 2,

				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
				}),
				textLine(titleNode, designHeight(titleNode), {
					Text = function()
						return title() or ""
					end,
					Visible = function()
						return title() ~= nil
					end,
				}),
				textLine(nameNode, designHeight(nameNode), {
					Text = player.DisplayName,
					TextColor3 = function()
						return if isVip() then VIP_NAME_COLOR else NAME_COLOR
					end,
				}),
				textLine(nameNode, USERNAME_HEIGHT, {
					Name = "Username",
					LayoutOrder = 3,
					Text = `@{player.Name}`,
					TextColor3 = USERNAME_COLOR,
					TextSize = USERNAME_TEXT_SIZE,
				}),
			}),
		}),
	}) :: BillboardGui
end

function Module:Init()
	OverheadTagClientService:SetTagBuilder(buildTag)
end

return Module
