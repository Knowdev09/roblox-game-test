--!strict

--[[
	The hotbar, the backpack window and the dragged item, built from the
	BackpackUI design. Everything it shows and does comes in as props, so a
	story can run it on sample items.
]]

const GuiService = game:GetService("GuiService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BackpackLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Backpack")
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
const InventoryDrag = require("./InventoryDrag")
const InventoryView = require("./InventoryView")

const action = Vide.action
const cleanup = Vide.cleanup
const create = Vide.create
const derive = Vide.derive
const effect = Vide.effect
const indexes = Vide.indexes
const source = Vide.source
const spring = Vide.spring
const untrack = Vide.untrack

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
type Stack = InventorySharedService.Stack
type Item = InventoryDrag.Item
type Sound = "PickUp" | "Drop" | "Hold" | "PutAway"

export type Props = {
	Stacks: () -> { [string]: Stack },
	Hotbar: () -> { string },
	Favorites: () -> { [string]: boolean },
	-- The key in the player's hand, or "".
	Held: () -> string,
	IsOpen: () -> boolean,
	-- Another window needs the hotbar's space.
	IsHotbarHidden: () -> boolean,
	-- Nothing can be held while the player is dead.
	IsAlive: () -> boolean,
	Toggle: () -> (),
	Close: () -> (),
	Hold: (key: string) -> (),
	PutAway: () -> (),
	SetSlot: (slot: number, key: string) -> (),
	SwapSlots: (first: number, second: number) -> (),
	ClearSlot: (slot: number) -> (),
	SetFavorite: (key: string, isFavorite: boolean) -> (),
	PlaySound: (sound: Sound) -> (),
	-- Calls back with an item's key when the player gets more of it.
	OnAdded: (callback: (key: string) -> ()) -> () -> (),
	-- Drawn under the hotbar, in its design pixels, with its top FooterHeight
	-- above the hotbar's usual bottom edge, which moves up to make room.
	Footer: ((position: UDim2, anchorPoint: Vector2) -> Instance)?,
	FooterHeight: number?,
}

-- Above the HUD, below the windows.
const DISPLAY_ORDER = 5
const HOTBAR_SIZE = InventorySharedService.HotbarSize
const CENTER = Vector2.new(0.5, 0.5)
const CENTER_POSITION = UDim2.fromScale(0.5, 0.5)
const WHITE = Color3.new(1, 1, 1)

-- From the design, in design pixels.
const WINDOW_SIZE = Vector2.new(864, 500)
const SLOT_HEIGHT = 88
const WINDOW_GAP = 12
const BOTTOM_MARGIN = 24
const FILTER_PANEL_SIZE = Vector2.new(568, 108)
-- Cells of the atlas.
const EMPTY_CELL = Vector2.new(340, 800)
const RARITY_CELLS: { [string]: Vector2 } = {
	Common = Vector2.new(868, 0),
	Uncommon = Vector2.new(868, 92),
	Rare = Vector2.new(868, 184),
	Epic = Vector2.new(868, 276),
	Legendary = Vector2.new(868, 368),
	Mythic = Vector2.new(868, 460),
}
const MUTATION_CELLS: { [string]: Vector2? } = {
	Gold = Vector2.new(912, 800),
	Diamond = Vector2.new(844, 800),
}

-- Short screens (phones) get a smaller margin, so the window can be larger.
const SHORT_BOTTOM_MARGIN = 8
-- Design pixels between the hotbar and its footer.
const FOOTER_GAP = 6
const TOP_GAP = 4
const REFERENCE_HEIGHT = 1080
const MINIMUM_SCALE = 0.55
const MAXIMUM_SCALE = 3
const MAXIMUM_WIDTH_SHARE = 0.95
-- Design pixels on each side that the HUD's button columns take.
const COLUMN_WIDTH = 144
-- Below this scale the small buttons get larger invisible hit areas.
const COMPACT_SCALE = 0.8

const OPEN_SECONDS = 0.22
const CLOSE_SECONDS = 0.14
const REDUCED_FADE_SECONDS = 0.1
const OPEN_SLIDE = 40
const CLOSED_SCALE = 0.94
const HIDDEN_OPENNESS = 0.02
const FILTER_SECONDS = 0.15
const ENTER_COUNT = 18
const ENTER_STAGGER = 0.015
const POP_PERIOD = 0.25
const POP_DAMPING = 0.6
-- Scale a second at the start of a pop: grows the tile by about a tenth.
const POP_VELOCITY = 4
const TARGET_SCALE = 1.08
const HELD_LIFT = 6
const RING_HIDDEN_SCALE = 0.8
const PULSE_SECONDS = 0.35
const HELD_NAME_SECONDS = 2
const SOURCE_TRANSPARENCY = 0.65
const SHADOW_TRANSPARENCY = 0.6

const RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
const SLOT_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
}

local Module = {}

-- Moves a node's contents into a centered Body, which can grow and shift
-- without pushing the neighbors in its list.
local function withBody(node: Node): Node
	const copy = table.clone(node)
	copy.Children = {
		{
			ClassName = "Frame",
			Name = "Body",
			Properties = {
				AnchorPoint = CENTER,
				BackgroundTransparency = 1,
				Position = CENTER_POSITION,
				Size = UDim2.fromScale(1, 1),
			},
			Children = node.Children,
		},
	}
	return copy
end

-- Puts the filter panel in a frame that clips it, so it can drop in from
-- under the toolbar.
local function withClip(node: Node): Node
	const panel = table.clone(node)
	panel.Name = "Panel"
	panel.Properties = table.clone(node.Properties)
	panel.Properties.Position = nil
	panel.Properties.Visible = nil
	return {
		ClassName = "Frame",
		Name = node.Name,
		Properties = {
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Position = node.Properties.Position,
			Size = node.Properties.Size,
			ZIndex = node.Properties.ZIndex,
		},
		Children = { panel },
	}
end

-- Design pixels the footer takes under the hotbar, set by build.
local footerHeight = 0

local function nodeAt(path: string): Node
	return InterfaceLayout.find(BackpackLayout :: any, path) :: Node
end

const TILE_NODE = withBody(nodeAt("Inventory/Window/Grid/Item1"))
const GHOST_NODE = nodeAt("DragGhost")
local HOTBAR_NODE = nodeAt("Hotbar")
for slot = 1, HOTBAR_SIZE do
	HOTBAR_NODE = InterfaceLayout.withChanged(HOTBAR_NODE, `Slots/Slot{slot}`, withBody)
end
const INVENTORY_NODE = InterfaceLayout.withChanged(
	InterfaceLayout.withoutItems(nodeAt("Inventory"), "Window/Grid"),
	"Window/FilterPanel",
	withClip
)

-- The chips are drawn in the color of what they filter.
local function chipColor(name: string): Color3
	return nodeAt(`Inventory/Window/FilterPanel/{name}/Button/Label`).Properties.TextColor3
end

--[[
	Real pixels for one design pixel of the hotbar, so the window fits between
	it and the top bar, which hides on phones while the window is open.
]]
function Module.scale(): number
	const size = InterfaceScreen.viewport()
	const isShort = InterfaceScreen.isShort()
	const margin = (if isShort then SHORT_BOTTOM_MARGIN else BOTTOM_MARGIN) + footerHeight
	const height = margin + SLOT_HEIGHT + WINDOW_GAP + WINDOW_SIZE.Y
	const topbarHeight = if isShort then 0 else InterfaceScreen.topbarHeight()
	return math.min(
		math.clamp(size.Y / REFERENCE_HEIGHT, MINIMUM_SCALE, MAXIMUM_SCALE),
		(size.Y - topbarHeight - TOP_GAP) / height,
		size.X * MAXIMUM_WIDTH_SHARE / WINDOW_SIZE.X
	)
end

-- A hotbar's distance from the bottom edge, in real pixels.
local function bottomMargin(): number
	const margin = if InterfaceScreen.isShort() then SHORT_BOTTOM_MARGIN else BOTTOM_MARGIN
	return (margin + footerHeight) * Module.scale()
end

-- The distance from the bottom edge to the window, which sits on the hotbar.
local function windowBottom(): number
	return bottomMargin() + (SLOT_HEIGHT + WINDOW_GAP) * Module.scale()
end

-- The window's own scale: on phones it fills the space above the hotbar,
-- between the HUD's columns.
local function windowScale(): number
	const scale = Module.scale()
	if not InterfaceScreen.isShort() then
		return scale
	end
	const size = InterfaceScreen.viewport()
	return math.max(
		scale,
		math.min(
			(size.Y - windowBottom() - TOP_GAP) / WINDOW_SIZE.Y,
			(size.X - 2 * COLUMN_WIDTH * scale) / WINDOW_SIZE.X
		)
	)
end

--[[
	Bindings that draw an item on a tile: its rarity plate, picture, mutation
	badge and count. An empty or unknown key draws an empty slot.
]]
local function itemFace(
	path: string,
	key: () -> string,
	count: () -> number,
	transparency: () -> number
): Bindings
	local function entry(): BrainrotCatalog.Entry?
		return BrainrotCatalog.getEntry(key())
	end
	return {
		[path] = {
			ImageRectOffset = function()
				const item = entry()
				return if item then RARITY_CELLS[item.Rarity] else EMPTY_CELL
			end,
			ImageTransparency = transparency,
		},
		[`{path}/Picture`] = {
			Visible = function()
				return entry() ~= nil
			end,
			Image = function()
				const item = entry()
				return if item then (BrainrotCatalog.smallPicture(item.Mutation, item.Name)) else ""
			end,
			ImageRectOffset = function()
				const item = entry()
				return if item
					then select(2, BrainrotCatalog.smallPicture(item.Mutation, item.Name))
					else Vector2.zero
			end,
			ImageTransparency = transparency,
		},
		[`{path}/Mutation`] = {
			Visible = function()
				const item = entry()
				return item ~= nil and MUTATION_CELLS[item.Mutation] ~= nil
			end,
			ImageRectOffset = function()
				const item = entry()
				return item and MUTATION_CELLS[item.Mutation] or Vector2.zero
			end,
			ImageTransparency = transparency,
		},
		[`{path}/Count`] = {
			Visible = function()
				return entry() ~= nil and count() > 1
			end,
			Text = function()
				return `x{count()}`
			end,
			TextTransparency = transparency,
			-- The badge hugs the tile's corner, as the design draws it.
			TextXAlignment = Enum.TextXAlignment.Right,
		},
		[`{path}/Count/UIStroke`] = { Transparency = transparency },
	}
end

local function addBindings(bindings: Bindings, added: Bindings)
	for path, binding in added do
		bindings[path] = binding
	end
end

--[[
	Builds the whole inventory UI. Call it inside a vide scope.
]]
function Module.build(props: Props): Instance
	footerHeight = if props.Footer then (props.FooterHeight or 0) + FOOTER_GAP else 0
	const isReducedMotion = source(GuiService.ReducedMotionEnabled)
	cleanup(GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
		isReducedMotion(GuiService.ReducedMotionEnabled)
	end))

	-- What the player typed and picked.
	const search = source("")
	const rarities = source({} :: { [string]: boolean })
	const mutations = source({} :: { [string]: boolean })
	const isFavoritesOnly = source(false)
	const sort = source("Rarity" :: InventoryView.Sort)
	const isFilterOpen = source(false)
	const selected = source("")
	-- The item waiting for the player to pick a slot, when all are full.
	const assigning = source("")

	-- Items this version of the game doesn't know stay saved but unseen.
	const knownStacks = derive(function()
		const known = {}
		for key, stack in props.Stacks() do
			if BrainrotCatalog.hasEntry(key) then
				known[key] = stack
			end
		end
		return known
	end)
	const listed = derive(function()
		return InventoryView.list(knownStacks(), props.Favorites(), {
			Search = search(),
			Rarities = rarities(),
			Mutations = mutations(),
			FavoritesOnly = isFavoritesOnly(),
			Sort = sort(),
			Hotbar = props.Hotbar(),
		})
	end)
	const places = derive(function()
		const byKey: { [string]: number } = {}
		for place, key in listed() do
			byKey[key] = place
		end
		return byKey
	end)

	local function countOf(key: string): number
		const stack = knownStacks()[key]
		return if stack then stack.Count else 0
	end

	-- A scale that can pop. Enter grows from nothing, after a delay.
	local function createPop()
		const goal = source(1)
		const scale, control = spring(goal, POP_PERIOD, POP_DAMPING)
		return {
			Scale = scale,
			Bump = function()
				if not isReducedMotion() then
					control({ velocity = POP_VELOCITY })
				end
			end,
			Enter = function(delaySeconds: number)
				if not isReducedMotion() then
					goal(0)
					scale(0)
					task.delay(delaySeconds, goal, 1)
				end
			end,
		}
	end
	type Pop = typeof(createPop())

	const tilePops: { [string]: Pop? } = {}
	const tileFrames: { [string]: GuiObject? } = {}
	const slotPops: { Pop } = {}
	const slotFrames: { [number]: GuiObject } = {}
	-- Which item a button is, for a gamepad's selection.
	const buttonItems: { [Instance]: { Key: string?, Slot: number? } } = {}
	local grid: ScrollingFrame? = nil
	local window: GuiObject? = nil
	local closeButton: GuiObject? = nil

	local function contains(object: GuiObject?, point: Vector2, padding: number): boolean
		if not object then
			return false
		end
		const inside = point - object.AbsolutePosition
		const size = object.AbsoluteSize
		return inside.X >= -padding
			and inside.Y >= -padding
			and inside.X <= size.X + padding
			and inside.Y <= size.Y + padding
	end

	-- An item's tile, if the grid is showing it.
	local function visibleTile(key: string): GuiObject?
		const frame = tileFrames[key]
		const isShown = frame
			and props.IsOpen()
			and places()[key] ~= nil
			and contains(grid, frame.AbsolutePosition + frame.AbsoluteSize / 2, 0)
		return if isShown then frame else nil
	end

	const drag = InventoryDrag.new({
		Scale = Module.scale,
		IsReducedMotion = isReducedMotion,
		FindTarget = function(point, item)
			-- The gaps between slots belong to the nearest one.
			const padding = 4 * Module.scale()
			for slot, frame in slotFrames do
				if contains(frame, point, padding) then
					return slot
				end
			end
			const isOverWindow = item.Slot and props.IsOpen() and contains(window, point, 0)
			return if isOverWindow then InventoryDrag.WindowTarget else nil
		end,
		FindHome = function(item)
			return if item.Slot then slotFrames[item.Slot] else visibleTile(item.Key)
		end,
		PickedUp = function()
			assigning("")
			props.PlaySound("PickUp")
		end,
		Dropped = function(item, target)
			if not target or target == item.Slot then
				return false, nil
			end
			props.PlaySound("Drop")
			if target == InventoryDrag.WindowTarget then
				props.ClearSlot(item.Slot :: number)
				-- Its tile comes back where the list puts it, and pops there.
				return true, nil
			elseif item.Slot then
				props.SwapSlots(item.Slot, target)
			else
				props.SetSlot(target, item.Key)
			end
			return true, slotFrames[target]
		end,
		Landed = function(item, target)
			const pop = if target == InventoryDrag.WindowTarget
				then tilePops[item.Key]
				else slotPops[target]
			if pop then
				pop.Bump()
			end
		end,
	})

	-- Sources change outside the effect that asked for it.
	local function cancelWhen(condition: () -> boolean)
		effect(function()
			if condition() then
				task.defer(drag.Cancel)
			end
		end)
	end
	cancelWhen(function()
		const item = drag.Current()
		return item ~= nil and knownStacks()[item.Key] == nil
	end)
	cancelWhen(function()
		const item = drag.Current()
		return item ~= nil and item.Slot ~= nil and props.Hotbar()[item.Slot] ~= item.Key
	end)
	cancelWhen(function()
		return not props.IsAlive()
	end)
	cancelWhen(function()
		return not props.IsOpen()
	end)

	local function toggleHold(key: string)
		if props.Held() == key then
			props.PlaySound("PutAway")
			props.PutAway()
		elseif props.IsAlive() then
			props.PlaySound("Hold")
			props.Hold(key)
		end
	end

	local function useSlot(slot: number)
		const waiting = assigning()
		if waiting ~= "" then
			assigning("")
			props.PlaySound("Drop")
			props.SetSlot(slot, waiting)
			slotPops[slot].Bump()
			return
		end
		const key = props.Hotbar()[slot]
		if countOf(key) > 0 then
			-- Its tile left the grid, so this is how the details reach it.
			if props.IsOpen() then
				selected(key)
			end
			toggleHold(key)
		end
	end

	local function selectItem(key: string)
		selected(key)
		assigning("")
	end

	local function toggleSelectedOnHotbar()
		const key = selected()
		const hotbar = props.Hotbar()
		const slot = InventorySharedService.findSlot(hotbar, key)
		if slot then
			props.ClearSlot(slot)
			return
		end
		const free = table.find(hotbar, InventorySharedService.EmptySlot)
		if free then
			props.PlaySound("Drop")
			props.SetSlot(free, key)
			slotPops[free].Bump()
		else
			-- Full: the slots pulse, and the next one pressed is used.
			assigning(if assigning() == key then "" else key)
		end
	end

	const isCompact = derive(function()
		return Module.scale() < COMPACT_SCALE
	end)
	-- Makes a small button easier to hit on a phone, reaching past its art by
	-- the given design pixels. It sits behind the button, which still gets the
	-- presses on its art.
	local function hitArea(
		left: number,
		top: number,
		right: number,
		bottom: number,
		activated: () -> ()
	): Instance
		return create("ImageButton")({
			Name = "HitArea",
			BackgroundTransparency = 1,
			ImageTransparency = 1,
			Position = UDim2.fromOffset(-left, -top),
			Selectable = false,
			Size = UDim2.new(1, left + right, 1, top + bottom),
			Visible = isCompact,
			ZIndex = 0,
			Activated = activated,
		})
	end

	-- The hotbar.

	const isPulsing = source(false)
	effect(function()
		if assigning() == "" then
			return
		end
		const pulse = task.spawn(function()
			while true do
				isPulsing(not untrack(isPulsing))
				task.wait(PULSE_SECONDS)
			end
		end)
		cleanup(function()
			task.cancel(pulse)
			isPulsing(false)
		end)
	end)

	const heldName = source("")
	const isHeldNameShown = source(false)
	effect(function()
		const entry = BrainrotCatalog.getEntry(props.Held())
		if not entry then
			isHeldNameShown(false)
			return
		end
		heldName(props.Held())
		isHeldNameShown(true)
		cleanup(task.delay(HELD_NAME_SECONDS, isHeldNameShown, false))
	end)
	const heldNameOpacity = spring(function()
		return if isHeldNameShown() then 1 else 0
	end, 0.2)
	local function heldNameTransparency(): number
		return math.clamp(1 - heldNameOpacity(), 0, 1)
	end

	const preferredInput = source(UserInputService.PreferredInput)
	cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		preferredInput(UserInputService.PreferredInput)
	end))

	-- A small blue number on a picture whose stack sits in that hotbar slot.
	local function assignedBadge(path: string, key: () -> string): Bindings
		const slot = derive(function()
			return if key() == ""
				then nil
				else InventorySharedService.findSlot(props.Hotbar(), key())
		end)
		return {
			[path] = {
				Visible = function()
					return slot() ~= nil
				end,
			},
			[`{path}/Number`] = {
				Text = function()
					return tostring(slot() or "")
				end,
			},
		}
	end

	const hotbarBindings: Bindings = {
		[""] = {
			Visible = function()
				return not props.IsHotbarHidden()
			end,
			Position = function()
				return UDim2.new(0.5, 0, 1, -bottomMargin())
			end,
			if props.Footer
				then props.Footer(UDim2.new(0.5, 0, 1, FOOTER_GAP), Vector2.new(0.5, 0))
				else nil,
		},
		UIScale = { Scale = Module.scale },
		["Bag/Button"] = { Activated = props.Toggle },
		["Bag/Button/KeyHint"] = {
			Visible = function()
				return preferredInput() == Enum.PreferredInput.KeyboardAndMouse
			end,
		},
		HeldName = {
			Visible = function()
				return heldNameOpacity() > 0.01
			end,
			Text = function()
				const entry = BrainrotCatalog.getEntry(heldName())
				return if entry then entry.Name else ""
			end,
			TextColor3 = function()
				const entry = BrainrotCatalog.getEntry(heldName())
				return if entry then chipColor(entry.Rarity) else WHITE
			end,
			TextTransparency = heldNameTransparency,
		},
		["HeldName/UIStroke"] = { Transparency = heldNameTransparency },
	}
	for slot = 1, HOTBAR_SIZE do
		const path = `Slots/Slot{slot}`
		const pop = createPop()
		slotPops[slot] = pop

		const key = derive(function()
			return props.Hotbar()[slot]
		end)
		-- Empty until a dropped item's ghost lands on it.
		const shownKey = derive(function()
			return if drag.Landing() == slot then "" else key()
		end)
		const count = derive(function()
			return countOf(key())
		end)
		const isHeld = derive(function()
			return count() > 0 and props.Held() == key()
		end)
		const isTarget = derive(function()
			return drag.Target() == slot
		end)
		const isSource = derive(function()
			const item = drag.Current()
			return item ~= nil and item.Slot == slot
		end)

		const size = spring(function()
			const isGrown = (isTarget() or isPulsing()) and not isReducedMotion()
			return if isGrown then TARGET_SCALE else 1
		end, 0.15)
		const lift = spring(function()
			return if isHeld() and not isReducedMotion() then HELD_LIFT else 0
		end, POP_PERIOD, POP_DAMPING)
		const isRingShown = derive(function()
			return isHeld() or isTarget() or assigning() ~= ""
		end)
		const ringSize = spring(function()
			return if isRingShown() or isReducedMotion() then 1 else RING_HIDDEN_SCALE
		end, POP_PERIOD, POP_DAMPING)

		hotbarBindings[path] = {
			action(function(frame: Instance)
				slotFrames[slot] = frame :: GuiObject
			end),
		}
		hotbarBindings[`{path}/Body`] = {
			Position = function()
				return UDim2.new(0.5, 0, 0.5, -lift())
			end,
			create("UIScale")({
				Scale = function()
					return size() * pop.Scale()
				end,
			}),
		}
		addBindings(
			hotbarBindings,
			itemFace(`{path}/Body/Button`, shownKey, count, function()
				return if isSource() then SOURCE_TRANSPARENCY else 0
			end)
		)
		const button = hotbarBindings[`{path}/Body/Button`]
		button.Activated = function()
			if drag.IsGamepad() then
				drag.Drop()
			elseif not drag.OwnsClick() then
				useSlot(slot)
			end
		end
		button.InputBegan = function(input: InputObject)
			if count() > 0 then
				drag.Press(input, { Key = key(), Slot = slot })
			end
		end
		table.insert(
			button,
			action(function(object: Instance)
				buttonItems[object] = { Slot = slot }
			end)
		)
		hotbarBindings[`{path}/Body/Button/Number`] = { Text = tostring(slot) }
		hotbarBindings[`{path}/Body/Button/Empty`] = {
			Visible = function()
				return shownKey() == ""
			end,
		}
		hotbarBindings[`{path}/Body/Ring`] = {
			AnchorPoint = CENTER,
			Position = CENTER_POSITION,
			Visible = isRingShown,
			ImageColor3 = function()
				-- Gold is the held item; white is where something can go.
				return if isTarget() or assigning() ~= ""
					then WHITE
					else nodeAt("Hotbar/Slots/Slot1/Ring").Properties.ImageColor3
			end,
			create("UIScale")({ Scale = ringSize }),
		}
	end

	-- The grid.

	local function tile(stack: () -> Stack, key: string): Instance
		const pop = createPop()
		tilePops[key] = pop
		cleanup(function()
			tilePops[key] = nil
			tileFrames[key] = nil
		end)
		const place = derive(function()
			return places()[key] or 0
		end)
		const isSource = derive(function()
			const item = drag.Current()
			return item ~= nil and item.Key == key and item.Slot == nil
		end)
		local function transparency(): number
			return if isSource() then SOURCE_TRANSPARENCY else 0
		end

		const bindings = itemFace("Body/Button", function()
			return key
		end, function()
			return stack().Count
		end, transparency)
		bindings[""] = {
			Name = key,
			LayoutOrder = place,
			Visible = function()
				return place() > 0
			end,
			action(function(frame: Instance)
				tileFrames[key] = frame :: GuiObject
			end),
		}
		bindings.Body = { create("UIScale")({ Scale = pop.Scale }) }
		bindings["Body/Ring"] = {
			Visible = function()
				return selected() == key
			end,
		}
		bindings["Body/Button/Favorite"] = {
			Visible = function()
				return props.Favorites()[key] == true
			end,
			ImageTransparency = transparency,
		}
		const button = bindings["Body/Button"]
		button.Activated = function()
			if drag.IsGamepad() then
				drag.Drop()
			elseif not drag.OwnsClick() then
				selectItem(key)
			end
		end
		button.InputBegan = function(input: InputObject)
			drag.Press(input, { Key = key })
		end
		table.insert(
			button,
			action(function(object: Instance)
				buttonItems[object] = { Key = key }
				cleanup(function()
					buttonItems[object] = nil
				end)
			end)
		)
		return InterfaceLayout.render(TILE_NODE, bindings)
	end

	-- Pops the first tiles in, one after another, when the list changes by a
	-- chip, the star or the sort.
	local isFirstList = true
	effect(function()
		sort()
		rarities()
		mutations()
		isFavoritesOnly()
		if isFirstList then
			return
		end
		task.defer(function()
			if grid then
				grid.CanvasPosition = Vector2.zero
			end
			for index, key in listed() do
				if index > ENTER_COUNT then
					break
				end
				const pop = tilePops[key]
				if pop then
					pop.Enter((index - 1) * ENTER_STAGGER)
				end
			end
		end)
	end)
	isFirstList = false

	cleanup(props.OnAdded(function(key)
		-- A new item's tile is built as its stack arrives.
		task.defer(function()
			const pop = tilePops[key]
			if pop then
				pop.Bump()
			end
			const slot = InventorySharedService.findSlot(props.Hotbar(), key)
			if slot then
				slotPops[slot].Bump()
			end
		end)
	end))

	-- The window.

	-- Opening and closing take different times, so each has its spring, and
	-- the one that takes over starts where the other was.
	local function openGoal(): number
		return if props.IsOpen() then 1 else 0
	end
	const rise, controlRise = spring(openGoal, OPEN_SECONDS)
	const fall, controlFall = spring(openGoal, CLOSE_SECONDS)
	const fade = spring(openGoal, REDUCED_FADE_SECONDS)
	local function openness(): number
		if isReducedMotion() then
			return fade()
		end
		return if props.IsOpen() then rise() else fall()
	end
	effect(function()
		const isOpen = props.IsOpen()
		untrack(function()
			if isOpen then
				controlRise({ position = fall() })
			else
				controlFall({ position = rise() })
			end
			return nil
		end)
	end)
	local function motion(): number
		return if isReducedMotion() then 1 else openness()
	end

	local function isAllOnHotbar(): boolean
		const hotbar = props.Hotbar()
		for key in knownStacks() do
			if not table.find(hotbar, key) then
				return false
			end
		end
		return true
	end

	const filterGoal = function()
		return if isFilterOpen() then 1 else 0
	end
	const filterSpring = spring(filterGoal, FILTER_SECONDS)
	local function filterOpenness(): number
		return if isReducedMotion() then filterGoal() else filterSpring()
	end

	const filterCount = derive(function()
		return InventoryView.countFilters(rarities(), mutations())
	end)
	const selectedEntry = derive(function()
		return if countOf(selected()) > 0 then BrainrotCatalog.getEntry(selected()) else nil
	end)
	const isSelectedHeld = derive(function()
		return selectedEntry() ~= nil and props.Held() == selected()
	end)
	local function isFavorite(): boolean
		return props.Favorites()[selected()] == true
	end

	local function toggleFilter()
		isFilterOpen(not isFilterOpen())
	end
	local function cycleSort()
		sort(InventoryView.nextSort(sort()))
	end
	local function toggleFavoritesOnly()
		isFavoritesOnly(not isFavoritesOnly())
	end
	local function toggleSelectedHold()
		toggleHold(selected())
	end
	local function toggleFavorite()
		props.SetFavorite(selected(), not isFavorite())
	end

	const gridDesign = nodeAt("Inventory/Window/Grid").Properties
	const emptyDesign = nodeAt("Inventory/Window/EmptyText").Properties

	const tiles = indexes(knownStacks, tile)
	const content = "Window/Details/Content"
	const windowBindings: Bindings = {
		[""] = {
			Position = function()
				const slide = OPEN_SLIDE * Module.scale() * (1 - motion())
				return UDim2.new(0.5, 0, 1, slide - windowBottom())
			end,
		},
		UIScale = {
			Scale = function()
				return windowScale() * (CLOSED_SCALE + (1 - CLOSED_SCALE) * motion())
			end,
		},
		Window = {
			action(function(object: Instance)
				window = object :: GuiObject
			end),
		},
		["Window/Subtitle"] = {
			Text = function()
				local total = 0
				for _, stack in knownStacks() do
					total += stack.Count
				end
				return if total == 1 then "1 brainrot" else `{total} brainrots`
			end,
		},
		["Window/Close"] = { hitArea(20, 11, 13, 12, props.Close) },
		["Window/Close/Button"] = {
			Activated = props.Close,
			action(function(object: Instance)
				closeButton = object :: GuiObject
			end),
		},
		["Window/Search/TextBox"] = {
			Vide.changed("Text", function(text: string)
				search(text)
			end),
		},
		["Window/Filter"] = { hitArea(4, 26, 4, 5, toggleFilter) },
		["Window/Filter/Button"] = { Activated = toggleFilter },
		["Window/Filter/Button/SelectedFace"] = {
			Visible = function()
				return filterCount() > 0
			end,
		},
		["Window/Filter/Button/Label"] = {
			Text = function()
				return if filterCount() > 0 then `Filter ({filterCount()})` else "Filter"
			end,
		},
		["Window/Sort"] = { hitArea(4, 26, 4, 5, cycleSort) },
		["Window/Sort/Button"] = { Activated = cycleSort },
		["Window/Sort/Button/Label"] = {
			Text = function()
				return `Sort: {sort()}`
			end,
		},
		["Window/Favorites"] = { hitArea(4, 26, 22, 5, toggleFavoritesOnly) },
		["Window/Favorites/Button"] = { Activated = toggleFavoritesOnly },
		["Window/Favorites/Button/SelectedFace"] = { Visible = isFavoritesOnly },
		["Window/Grid"] = {
			Position = function()
				return (gridDesign.Position :: UDim2)
					+ UDim2.fromOffset(0, FILTER_PANEL_SIZE.Y * filterOpenness())
			end,
			Size = function()
				return (gridDesign.Size :: UDim2)
					- UDim2.fromOffset(0, FILTER_PANEL_SIZE.Y * filterOpenness())
			end,
			ScrollingEnabled = function()
				return drag.Current() == nil
			end,
			action(function(object: Instance)
				grid = object :: ScrollingFrame
			end),
			tiles,
		},
		["Window/EmptyText"] = {
			Position = function()
				return (emptyDesign.Position :: UDim2)
					+ UDim2.fromOffset(0, FILTER_PANEL_SIZE.Y / 2 * filterOpenness())
			end,
			Visible = function()
				return #listed() == 0
			end,
			Text = function()
				if next(knownStacks()) == nil then
					return "No brainrots yet"
				elseif isAllOnHotbar() then
					return "All your brainrots are on the hotbar"
				elseif isFavoritesOnly() and next(props.Favorites()) == nil then
					return "Star a brainrot to see it here"
				end
				return emptyDesign.Text
			end,
		},
		["Window/FilterPanel"] = {
			Size = function()
				return UDim2.fromOffset(
					FILTER_PANEL_SIZE.X,
					FILTER_PANEL_SIZE.Y * math.clamp(filterOpenness(), 0, 1)
				)
			end,
			Visible = function()
				return filterOpenness() > HIDDEN_OPENNESS
			end,
		},
		["Window/FilterPanel/Panel"] = {
			Position = function()
				return UDim2.fromOffset(0, -FILTER_PANEL_SIZE.Y * (1 - filterOpenness()))
			end,
		},
		["Window/Details/EmptyText"] = {
			Visible = function()
				return selectedEntry() == nil
			end,
		},
		[content] = {
			Visible = function()
				return selectedEntry() ~= nil
			end,
		},
		[`{content}/ItemName`] = {
			Text = function()
				const entry = selectedEntry()
				return if entry then entry.Name else ""
			end,
		},
		[`{content}/Rarity`] = {
			Text = function()
				const entry = selectedEntry()
				return if entry then entry.Rarity else ""
			end,
			TextColor3 = function()
				const entry = selectedEntry()
				return if entry then chipColor(entry.Rarity) else WHITE
			end,
		},
		[`{content}/ValueBox/Value`] = {
			Text = function()
				return InterfaceFormat.formatWorth(BrainrotCatalog.worth(selected()))
			end,
		},
		[`{content}/MutationBox/Value`] = {
			Text = function()
				const entry = selectedEntry()
				return if entry then entry.Mutation else ""
			end,
			TextColor3 = function()
				const entry = selectedEntry()
				return if entry then chipColor(entry.Mutation) else WHITE
			end,
		},
		[`{content}/Hotbar`] = {
			hitArea(8, 12, 8, 4, toggleSelectedOnHotbar),
			Visible = function()
				return not props.IsHotbarHidden()
			end,
		},
		[`{content}/Hotbar/Button`] = { Activated = toggleSelectedOnHotbar },
		[`{content}/Hotbar/Button/Label`] = {
			Text = function()
				if assigning() ~= "" then
					return "Pick a slot"
				end
				return if InventorySharedService.findSlot(props.Hotbar(), selected())
					then "Take off hotbar"
					else "Add to hotbar"
			end,
		},
		[`{content}/Hold`] = { hitArea(8, 4, 4, 12, toggleSelectedHold) },
		[`{content}/Hold/Button`] = { Activated = toggleSelectedHold },
		[`{content}/Hold/Button/SelectedFace`] = { Visible = isSelectedHeld },
		[`{content}/Hold/Button/Label`] = {
			Text = function()
				return if isSelectedHeld() then "Put Away" else "Hold"
			end,
		},
		[`{content}/Favorite`] = { hitArea(4, 4, 12, 12, toggleFavorite) },
		[`{content}/Favorite/Button`] = { Activated = toggleFavorite },
		[`{content}/Favorite/Button/SelectedFace`] = { Visible = isFavorite },
	}
	addBindings(windowBindings, assignedBadge(`{content}/Preview/Assigned`, selected))
	const preview = itemFace(`{content}/Preview`, function()
		return selected()
	end, function()
		return 1
	end, function()
		return 0
	end)
	for _, part in { "", "/Picture" } do
		windowBindings[`{content}/Preview{part}`] = preview[`{content}/Preview{part}`]
	end

	local function bindChip(name: string, group: Vide.Source<{ [string]: boolean }>)
		const chip = `Window/FilterPanel/Panel/{name}`
		local function isSelected(): boolean
			return group()[name] == true
		end
		local function toggle()
			const changed = table.clone(group())
			if changed[name] then
				changed[name] = nil
			else
				changed[name] = true
			end
			group(changed)
		end
		windowBindings[chip] = { hitArea(4, 12, 4, 12, toggle) }
		windowBindings[`{chip}/Button`] = { Activated = toggle }
		windowBindings[`{chip}/Button/SelectedFace`] = { Visible = isSelected }
		windowBindings[`{chip}/Button/Label`] = {
			TextColor3 = function()
				return if isSelected() then WHITE else chipColor(name)
			end,
		}
	end
	for _, rarity in RARITIES do
		bindChip(rarity, rarities)
	end
	for _, mutation in BrainrotCatalog.Mutations do
		bindChip(mutation, mutations)
	end
	local function clearFilters()
		if filterCount() > 0 then
			rarities({})
			mutations({})
		end
	end
	windowBindings["Window/FilterPanel/Panel/Clear"] = { hitArea(4, 12, 4, 12, clearFilters) }
	windowBindings["Window/FilterPanel/Panel/Clear/Button"] = { Activated = clearFilters }

	effect(function()
		if not props.IsOpen() then
			assigning("")
		end
	end)

	-- Keys and gamepad.

	local function cycleHotbar(step: number)
		const hotbar = props.Hotbar()
		const start = InventorySharedService.findSlot(hotbar, props.Held())
			or (if step > 0 then 0 else HOTBAR_SIZE + 1)
		for offset = 1, HOTBAR_SIZE do
			const slot = (start + step * offset - 1) % HOTBAR_SIZE + 1
			if countOf(hotbar[slot]) > 0 then
				if hotbar[slot] ~= props.Held() then
					toggleHold(hotbar[slot])
				end
				return
			end
		end
	end

	local function pickUpSelected()
		const object = GuiService.SelectedObject
		const item = object and buttonItems[object]
		if not object or not item then
			return
		end
		const key = item.Key or props.Hotbar()[item.Slot :: number]
		if countOf(key) > 0 then
			drag.PickUp(
				{ Key = key, Slot = item.Slot },
				object.AbsolutePosition + object.AbsoluteSize / 2
			)
		end
	end

	cleanup(UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		const keyCode = input.KeyCode
		-- A selected button processes the gamepad's input, so these come first.
		if keyCode == Enum.KeyCode.ButtonX then
			pickUpSelected()
		elseif keyCode == Enum.KeyCode.ButtonB then
			if drag.Current() then
				drag.Cancel()
			elseif assigning() ~= "" then
				assigning("")
			elseif props.IsOpen() then
				props.Close()
			end
		elseif isProcessed then
			return
		elseif
			props.IsHotbarHidden()
			and (
				SLOT_KEYS[keyCode]
				or keyCode == Enum.KeyCode.ButtonR1
				or keyCode == Enum.KeyCode.ButtonL1
			)
		then
			return
		elseif SLOT_KEYS[keyCode] then
			useSlot(SLOT_KEYS[keyCode])
		elseif keyCode == Enum.KeyCode.G or keyCode == Enum.KeyCode.ButtonY then
			props.Toggle()
		elseif keyCode == Enum.KeyCode.ButtonR1 then
			cycleHotbar(1)
		elseif keyCode == Enum.KeyCode.ButtonL1 then
			cycleHotbar(-1)
		end
	end))
	cleanup(GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		const object = GuiService.SelectedObject
		if object then
			drag.MoveTo(object)
		end
	end))
	-- A gamepad needs something selected to move from.
	effect(function()
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
			return
		end
		if props.IsOpen() then
			task.defer(function()
				const first = tileFrames[listed()[1] or ""]
				GuiService.SelectedObject = if first
					then first:FindFirstChildWhichIsA("GuiButton", true)
					else closeButton
			end)
		else
			GuiService.SelectedObject = nil
		end
	end)

	-- The ghost, in its own layer above the hotbar and the window.

	local ghostFrame: GuiObject? = nil
	local function ghostKey(): string
		const item = drag.GhostItem()
		return if item then item.Key else ""
	end
	const shadow = spring(function()
		return if drag.Current() then SHADOW_TRANSPARENCY else 1
	end, 0.15)
	const ghostBindings = itemFace("Tile", ghostKey, function()
		return countOf(ghostKey())
	end, function()
		return 0
	end)
	ghostBindings[""] = {
		Position = function()
			const position = drag.GhostPosition()
			const parent = ghostFrame and ghostFrame.Parent :: GuiBase2d?
			const origin = if parent then parent.AbsolutePosition else Vector2.zero
			return UDim2.fromOffset(position.X - origin.X, position.Y - origin.Y)
		end,
		Rotation = drag.GhostTilt,
		Visible = function()
			return drag.GhostItem() ~= nil
		end,
		action(function(object: Instance)
			ghostFrame = object :: GuiObject
		end),
	}
	ghostBindings.UIScale = {
		Scale = function()
			return Module.scale() * drag.GhostScale()
		end,
	}
	ghostBindings.Shadow = { BackgroundTransparency = shadow }

	return create("Frame")({
		Name = "Backpack",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = DISPLAY_ORDER,

		create("Frame")({
			Name = "Screen",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),

			InterfaceLayout.render(HOTBAR_NODE, hotbarBindings),
			-- The window fades as one, as every window does.
			create("CanvasGroup")({
				Name = "Fade",
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return math.clamp(1 - openness(), 0, 1)
				end,
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return props.IsOpen() or openness() > HIDDEN_OPENNESS
				end,

				InterfaceLayout.render(INVENTORY_NODE, windowBindings),
			}),
		}),
		create("Frame")({
			Name = "Drag",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 2,

			InterfaceLayout.render(GHOST_NODE, ghostBindings),
		}),
	})
end

return Module
