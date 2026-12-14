--!strict

--[[
	Builds UI from the layout modules in Modules/InterfaceLayouts (made from
	the Studio designs by tools/ui/import-designs.luau) and lets screen code
	bind values, events and extra children to parts of it by path.
]]

const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Signal = require("@game/ReplicatedStorage/Packages/Signal")
const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceScreen = require("./InterfaceScreen")

const create = Vide.create
const source = Vide.source
const spring = Vide.spring

const BUTTON_NAME = "Button"
const HOVER_SCALE = 1.06
const PRESS_SCALE = 0.92
const BUTTON_SPRING_PERIOD = 0.25
const BUTTON_SPRING_DAMPING = 0.6
const CENTER = Vector2.new(0.5, 0.5)
const CENTER_POSITION = UDim2.fromScale(0.5, 0.5)
const TEXT_CLASSES = { TextLabel = true, TextButton = true, TextBox = true }
const WINDOW_CLOSED_OFFSET = UDim2.fromScale(0, 0.06)
-- A closed window shrinks to this share of its size as it slides away.
const WINDOW_CLOSED_SCALE = 0.85
const WINDOW_SPRING_PERIOD = 0.25
-- Below this much of the way open, a closing window is switched off.
const WINDOW_HIDDEN_OPENNESS = 0.03

export type Node = {
	ClassName: string,
	Name: string,
	Properties: { [string]: any },
	Children: { Node },
}

--[[
	Values for parts of a layout, keyed by path: child names joined with "/"
	from below the root, such as "Confirm/Window/Close/Button". The root
	itself is "". String keys set properties or connect events, as in
	vide's create; number keys add children.
]]
export type Bindings = { [string]: { [any]: any } }

export type WindowProps = {
	Layout: Node,
	IsOpen: () -> boolean,
	Close: () -> (),
	Bindings: Bindings?,
	DisplayOrder: number?,
}

export type ScreenProps = {
	Layout: Node,
	Visible: (() -> boolean)?,
	Bindings: Bindings?,
	DisplayOrder: number?,
}

local Module = {}

-- Fires "Hover" or "Press" when the player touches an animated button, so
-- sound can follow every button without each screen wiring it.
Module.ButtonFeedback = Signal.new()

local function joinPath(path: string, name: string): string
	return if path == "" then name else `{path}/{name}`
end

--[[
	UI rule 1: every animated button is an ImageButton named Button that
	fills a holder frame, so it can grow and shrink without moving the
	neighbors in a list layout.
]]
local function animateButton(properties: { [any]: any })
	const isHovered = source(false)
	const isPressed = source(false)
	const scale = spring(function()
		return if isPressed() then PRESS_SCALE elseif isHovered() then HOVER_SCALE else 1
	end, BUTTON_SPRING_PERIOD, BUTTON_SPRING_DAMPING)

	properties.AnchorPoint = CENTER
	properties.Position = CENTER_POSITION
	-- A UIScale grows the icon and label with the button, around its center;
	-- resizing the button would leave its pixel-placed contents behind.
	table.insert(properties, create("UIScale")({ Scale = scale }))
	properties.MouseEnter = function()
		-- A tap has no hover, and the leave event that would undo it may not come.
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			isHovered(true)
			Module.ButtonFeedback:Fire("Hover")
		end
	end
	properties.MouseLeave = function()
		isHovered(false)
		isPressed(false)
	end
	properties.MouseButton1Down = function()
		isPressed(true)
		Module.ButtonFeedback:Fire("Press")
		-- MouseButton1Up and MouseLeave don't come when a drag ends elsewhere.
		local released: RBXScriptConnection
		released = UserInputService.InputEnded:Connect(function(input: InputObject)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				released:Disconnect()
				isPressed(false)
			end
		end)
	end
end

--[[
	What a screen's design root becomes: a full-screen layer of the one GameUI
	ScreenGui (see InterfaceClientService). ZIndex orders the layers.
]]
local LAYER_PROPERTIES = {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
}

local function build(
	node: Node,
	path: string,
	bindings: Bindings,
	usedPaths: { [string]: boolean }
): Instance
	const isScreen = node.ClassName == "ScreenGui"
	const className = if isScreen then "Frame" else node.ClassName
	const properties: { [any]: any } =
		table.clone(if isScreen then LAYER_PROPERTIES else node.Properties)
	properties.Name = node.Name
	if node.ClassName == "ImageButton" and node.Name == BUTTON_NAME then
		animateButton(properties)
	end
	-- UI rule: text is always centered in its box.
	if TEXT_CLASSES[node.ClassName] then
		properties.TextXAlignment = Enum.TextXAlignment.Center
		properties.TextYAlignment = Enum.TextYAlignment.Center
	end
	for _, child in node.Children do
		table.insert(properties, build(child, joinPath(path, child.Name), bindings, usedPaths))
	end

	const binding = bindings[path]
	if binding then
		usedPaths[path] = true
		for key, value in binding do
			if typeof(key) == "number" then
				table.insert(properties, value)
			else
				properties[key] = value
			end
		end
	end

	-- vide types create by class name, which a layout only knows at runtime.
	return (create :: any)(className)(properties)
end

local function mergeBindings(defaults: Bindings, overrides: Bindings?): Bindings
	const merged = table.clone(defaults)
	for path, binding in overrides or {} :: Bindings do
		const combined = table.clone(merged[path] or {})
		for key, value in binding do
			if typeof(key) == "number" then
				table.insert(combined, value)
			else
				combined[key] = value
			end
		end
		merged[path] = combined
	end
	return merged
end

--[[
	Builds a layout node and everything under it. Call it inside a vide scope.
	In Studio, warns about binding paths the layout does not have.
]]
function Module.render(node: Node, bindings: Bindings?): Instance
	const usedPaths = {}
	const instance = build(node, "", bindings or {}, usedPaths)
	if bindings and RunService:IsStudio() then
		for path in bindings do
			if not usedPaths[path] then
				warn(`Layout {node.Name} has no part at "{path}"`)
			end
		end
	end
	return instance
end

--[[
	Returns the node at a path below the given node, or nil.
]]
function Module.find(node: Node, path: string): Node?
	local current: Node? = node
	for name in string.gmatch(path, "[^/]+") do
		if not current then
			return nil
		end
		local found: Node? = nil
		for _, child in current.Children do
			if child.Name == name then
				found = child
				break
			end
		end
		current = found
	end
	return current
end

--[[
	Returns a copy of the layout with more items in the list at the path, each
	a copy of the item called sourceName, for lists longer than their design.
]]
function Module.withCopies(
	node: Node,
	path: string,
	sourceName: string,
	copyNames: { string }
): Node
	const names = string.split(path, "/")

	local function extend(current: Node, depth: number): Node
		const copy = table.clone(current)
		copy.Children = table.clone(current.Children)
		if depth > #names then
			const item = Module.find(current, sourceName) :: Node
			for _, copyName in copyNames do
				const added = table.clone(item)
				added.Name = copyName
				added.Properties = table.clone(item.Properties)
				-- Items sort by it, and the design numbers them from 1.
				added.Properties.LayoutOrder = #copy.Children
				table.insert(copy.Children, added)
			end
			return copy
		end
		for index, child in current.Children do
			if child.Name == names[depth] then
				copy.Children[index] = extend(child, depth + 1)
			end
		end
		return copy
	end

	return extend(node, 1)
end

--[[
	Returns a copy of the layout where the node at the path keeps only its
	layout objects (UIListLayout, UIPadding, ...), so code can fill a list
	whose design holds sample items.
]]
function Module.withoutItems(node: Node, path: string): Node
	const names = string.split(path, "/")

	local function strip(current: Node, depth: number): Node
		const copy = table.clone(current)
		copy.Children = {}
		if depth > #names then
			for _, child in current.Children do
				if string.sub(child.ClassName, 1, 2) == "UI" then
					table.insert(copy.Children, child)
				end
			end
			return copy
		end
		for _, child in current.Children do
			if child.Name == names[depth] then
				table.insert(copy.Children, strip(child, depth + 1))
			else
				table.insert(copy.Children, child)
			end
		end
		return copy
	end

	return strip(node, 1)
end

--[[
	Returns a copy of the layout with the node at the path replaced by what
	change returns for it.
]]
function Module.withChanged(node: Node, path: string, change: (node: Node) -> Node): Node
	const names = string.split(path, "/")

	local function copyTo(current: Node, depth: number): Node
		if depth > #names then
			return change(current)
		end
		const copy = table.clone(current)
		copy.Children = table.clone(current.Children)
		for index, child in current.Children do
			if child.Name == names[depth] then
				copy.Children[index] = copyTo(child, depth + 1)
			end
		end
		return copy
	end

	return copyTo(node, 1)
end

local function mainFrameOf(layout: Node): Node
	for _, child in layout.Children do
		if child.ClassName == "Frame" then
			return child
		end
	end
	error("A window layout needs a main frame")
end

-- The top and bottom edge of everything in a window's main frame, such as the
-- Index's Claim All button below its window.
local function verticalBounds(main: Node): (number, number)
	const height = (main.Properties.Size :: UDim2).Y.Offset
	local top, bottom = math.huge, -math.huge
	for _, child in main.Children do
		const size = child.Properties.Size :: UDim2?
		if child.Name == "UIScale" or not size then
			continue
		end
		const position = (child.Properties.Position or UDim2.new()) :: UDim2
		const anchor = (child.Properties.AnchorPoint or Vector2.zero) :: Vector2
		const childHeight = size.Y.Scale * height + size.Y.Offset
		const childTop = position.Y.Scale * height + position.Y.Offset - anchor.Y * childHeight
		top = math.min(top, childTop)
		bottom = math.max(bottom, childTop + childHeight)
	end
	return top, bottom
end

--[[
	A window screen (UI rules 3 to 5): its centered square main frame fills
	80% of the screen height and slides up as it opens. The red X closes it.
]]
function Module.window(props: WindowProps): Instance
	const layout = props.Layout
	const main = mainFrameOf(layout)
	const designSize = (main.Properties.Size :: UDim2).Y.Offset
	const window = Module.find(main, "Window") or main
	const top, bottom = verticalBounds(main)
	const fitScale = InterfaceScreen.windowScale(
		designSize,
		Vector2.new((window.Properties.Size :: UDim2).X.Offset, bottom - top)
	)
	const offCenter = (top + bottom - designSize) / 2
	-- 0 closed, 1 open. Closing plays the opening backwards, then switches
	-- the window off.
	const openness = spring(function()
		return if props.IsOpen() then 1 else 0
	end, WINDOW_SPRING_PERIOD)

	const defaults: Bindings = {
		[""] = {
			Visible = function()
				return props.IsOpen() or openness() > WINDOW_HIDDEN_OPENNESS
			end,
			ZIndex = props.DisplayOrder,
		},
		[main.Name] = {
			Position = function()
				const shift = if InterfaceScreen.isShort() then offCenter * fitScale() else 0
				return CENTER_POSITION
					+ WINDOW_CLOSED_OFFSET:Lerp(UDim2.new(), openness())
					- UDim2.fromOffset(0, shift)
			end,
		},
		[`{main.Name}/UIScale`] = {
			Scale = function()
				return fitScale() * (WINDOW_CLOSED_SCALE + (1 - WINDOW_CLOSED_SCALE) * openness())
			end,
		},
	}
	const closePath = `{main.Name}/Window/Close/Button`
	if Module.find(layout, closePath) then
		defaults[closePath] = { Activated = props.Close }
	end

	const gui = Module.render(layout, mergeBindings(defaults, props.Bindings))
	-- The whole window fades as one in a CanvasGroup. It covers the screen
	-- because it clips, and window art reaches outside the main frame.
	const fade = create("CanvasGroup")({
		Name = "Fade",
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return math.clamp(1 - openness(), 0, 1)
		end,
		Size = UDim2.fromScale(1, 1),
	})
	const mainFrame = gui:FindFirstChild(main.Name) :: Instance
	mainFrame.Parent = fade
	fade.Parent = gui
	return gui
end

--[[
	A full-screen UI (the HUD, toasts, the tutorial): each top-level part
	keeps its anchor and grows with the screen height.
]]
function Module.screen(props: ScreenProps): Instance
	const defaults: Bindings = {
		[""] = {
			Visible = props.Visible or true,
			ZIndex = props.DisplayOrder,
		},
	}
	for _, part in props.Layout.Children do
		const scalePath = `{part.Name}/UIScale`
		if Module.find(props.Layout, scalePath) then
			defaults[scalePath] = { Scale = InterfaceScreen.partScale }
		end
	end

	return Module.render(props.Layout, mergeBindings(defaults, props.Bindings))
end

return Module
