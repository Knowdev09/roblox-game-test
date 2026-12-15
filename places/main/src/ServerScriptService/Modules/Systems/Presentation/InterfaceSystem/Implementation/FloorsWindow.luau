--!strict

--[[
	The Floors window: a row for every floor. Open ones take the player there,
	the next one can be bought, and the rest are locked.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const FactorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySharedService"
)
const LevelSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LevelSystem/SystemPackage/LevelSharedService"
)

const FloorsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Floors")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceParts = require("./InterfaceParts")

const derive = Vide.derive
const values = Vide.values

const LIST = "Floors/Window/List"
-- Height of the dark lip at the bottom of the gray button art.
const BUTTON_LIP = 8
const DISPLAY_FLOOR = 0
const HEADQUARTERS_FLOOR = 1

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
type Saved = { Built: boolean, Floors: number }

local Module = {}

local function rowNode(name: string): Node
	return InterfaceParts.nodeAt(FloorsLayout :: any, `{LIST}/{name}`)
end

-- Press handlers may yield, so each runs on its own.
local function act(action: string, floor: number?)
	task.spawn(function()
		FactoryClientService:ActAsync(action, floor)
	end)
end

-- A floor's own brainrot. The headquarters makes none, so it shows the house.
local function floorIcon(floor: number): { [any]: any }
	const name = FactorySharedService.getBrainrot(floor)
	if not name then
		const house = InterfaceParts.nodeAt(rowNode("Floor0"), "Background/Icon").Properties
		return {
			Image = house.Image,
			ImageRectOffset = house.ImageRectOffset,
			ImageRectSize = house.ImageRectSize,
		}
	end
	const image, offset, size = BrainrotCatalog.smallPicture("Normal", name)
	return { Image = image, ImageRectOffset = offset, ImageRectSize = size }
end

local function openRow(floor: number): Instance
	const bindings: Bindings = {
		[""] = { Name = `Floor{floor}`, LayoutOrder = floor },
		["Background/Go/Button"] = {
			Activated = function()
				InterfaceClientService:CloseWindow()
				act("GoToFloor", floor)
			end,
		},
	}
	if floor == DISPLAY_FLOOR then
		return InterfaceLayout.render(rowNode("Floor0"), bindings)
	end
	bindings["Background/Icon"] = floorIcon(floor)
	bindings["Background/Name"] = { Text = `Floor {floor}` }
	bindings["Background/Brainrot"] = {
		Text = if floor == HEADQUARTERS_FLOOR
			then "Headquarters"
			else FactorySharedService.getBrainrot(floor),
	}
	return InterfaceLayout.render(rowNode("Floor1"), bindings)
end

local function nextRow(floor: number, coins: () -> number, level: () -> number): Instance
	const node = rowNode("Floor3")
	const price = FactorySharedService.getFloorPrice(floor) or 0
	const neededLevel = LevelSharedService.getFloorLevel(floor - FactorySharedService.FirstFloor)
	local function isLevelShort(): boolean
		return level() < neededLevel
	end
	const button = InterfaceParts.grayWhen(
		InterfaceParts.nodeAt(node, "Background/Go/Button").Properties,
		function()
			return isLevelShort() or coins() < price
		end
	)
	button.Activated = function()
		act("BuyFloor")
	end
	return InterfaceLayout.render(node, {
		[""] = { Name = `Floor{floor}`, LayoutOrder = floor },
		["Background/Name"] = { Text = `Floor {floor}` },
		["Background/Brainrot"] = { Text = FactorySharedService.getBrainrot(floor) },
		["Background/Go/Button"] = button,
		["Background/Go/Button/Label"] = {
			Text = function()
				return if isLevelShort()
					then `Lv {neededLevel}`
					else InterfaceFormat.formatCash(price)
			end,
		},
	})
end

-- The design cuts its locked row short, so it takes the shape of the row above
-- and the gray button from the Titles window.
local function lockedRow(floor: number): Instance
	const node = rowNode("Floor4")
	const row = rowNode("Floor3")
	const background = InterfaceParts.nodeAt(row, "Background").Properties
	const go = InterfaceParts.nodeAt(row, "Background/Go").Properties
	const gray = InterfaceParts.nodeAt(
		TitlesLayout :: any,
		"Titles/Window/List/Title1/Background/Equip/Button"
	).Properties
	const graySize = gray.ImageRectSize :: Vector2
	const goSize = go.Size :: UDim2
	const icon = InterfaceParts.nodeAt(node, "Background/Go/Button/Icon").Properties
	const iconSize = (icon.Size :: UDim2).X.Offset
	return InterfaceLayout.render(node, {
		[""] = { Name = `Floor{floor}`, LayoutOrder = floor, Size = row.Properties.Size },
		["Background"] = {
			ImageRectOffset = background.ImageRectOffset,
			ImageRectSize = background.ImageRectSize,
		},
		["Background/Name"] = { Text = `Floor {floor}` },
		["Background/Go"] = { Position = go.Position, Size = go.Size },
		["Background/Go/Button"] = {
			Image = gray.Image,
			ImageRectOffset = gray.ImageRectOffset,
			ImageRectSize = graySize,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(16, 16, graySize.X - 16, graySize.Y - 16),
			Activated = function()
				InterfaceClientService:Notify("Info", "Open the floor below first")
			end,
		},
		-- Centered over the button's face, above its bottom lip.
		["Background/Go/Button/Icon"] = {
			Position = UDim2.fromOffset(
				(goSize.X.Offset - iconSize) / 2,
				(goSize.Y.Offset - BUTTON_LIP - iconSize) / 2
			),
		},
	})
end

--[[
	What the window's parts show and do. factory() is the player's saved
	factory, nil until loaded. Render it without the list's sample rows.
]]
function Module.bindings(factory: () -> Saved?, coins: () -> number, level: () -> number): Bindings
	-- "3/Next": a row is built again only when its floor opens or becomes next.
	const rows = derive(function(): { string }
		const saved = factory()
		const isBuilt = saved ~= nil and saved.Built
		const highest = if saved and isBuilt then saved.Floors else -1
		const list = {}
		for floor = DISPLAY_FLOOR, FactorySharedService.MaxFloor do
			const isNext = isBuilt and floor == highest + 1
			const kind = if floor <= highest then "Open" elseif isNext then "Next" else "Locked"
			table.insert(list, `{floor}/{kind}`)
		end
		return list
	end)
	return {
		[LIST] = {
			values(rows, function(key: string): Instance
				const floor, kind = string.match(key, "^(%d+)/(%a+)$")
				const number = tonumber(floor) or 0
				if kind == "Open" then
					return openRow(number)
				elseif kind == "Next" then
					return nextRow(number, coins, level)
				end
				return lockedRow(number)
			end),
		},
	}
end

return Module
