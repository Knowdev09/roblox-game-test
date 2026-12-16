--!strict

--[[
	The motion notes in G's designs (pop, slide in, pulse, wiggle, kick), as
	values to bind. Call these inside a vide scope. Each one runs its frame
	clock only while its UI is shown.
]]

const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require("./InterfaceLayout")

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node

const cleanup = Vide.cleanup
const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source
const spring = Vide.spring

const POP_PERIOD = 0.35
-- Under 1, so a pop overshoots a little and settles.
const POP_DAMPING = 0.55
const SLIDE_PERIOD = 0.3
-- Seconds one pulse or one kick takes.
const PULSE_LENGTH = 0.35
const KICK_LENGTH = 0.15
const WIGGLE_LENGTH = 0.6
const WIGGLE_SWINGS = 2
const CENTER = Vector2.new(0.5, 0.5)

local Module = {}

--[[
	True from `delay` seconds after `isOn` turns true, until it turns false.
]]
function Module.after(isOn: () -> boolean, delay: number): () -> boolean
	const reached = source(false)
	effect(function()
		-- Set from a thread, as an effect may not set a source itself.
		if isOn() then
			cleanup(task.delay(delay, reached, true))
		else
			cleanup(task.defer(reached, false))
		end
	end)
	return derive(function()
		return isOn() and reached()
	end)
end

--[[
	Seconds since `isOn` last turned true, counted every frame while it is.
]]
function Module.clock(isOn: () -> boolean): () -> number
	const elapsed = source(0)
	effect(function()
		if not isOn() then
			return
		end
		const started = os.clock()
		cleanup(RunService.RenderStepped:Connect(function()
			elapsed(os.clock() - started)
		end))
	end)
	return elapsed
end

--[[
	A scale that pops from 0 to 1 `delay` seconds after `isOn` turns true.
]]
function Module.pop(isOn: () -> boolean, delay: number): () -> number
	const shown = Module.after(isOn, delay)
	const scale = spring(function()
		return if shown() then 1 else 0
	end, POP_PERIOD, POP_DAMPING)
	return function()
		return math.max(scale(), 0)
	end
end

--[[
	A scale that swells to `size` and back, `start` seconds after `isOn` turns
	true, then again every `every` seconds when given.
]]
function Module.pulse(
	isOn: () -> boolean,
	size: number,
	start: number,
	every: number?
): () -> number
	const elapsed = Module.clock(isOn)
	return function()
		local time = elapsed() - start
		if time < 0 then
			return 1
		end
		if every then
			time %= every
		end
		if time > PULSE_LENGTH then
			return 1
		end
		return 1 + (size - 1) * math.sin(math.pi * time / PULSE_LENGTH)
	end
end

--[[
	A rotation that swings `degrees` either way and settles, `start` seconds
	after `isOn` turns true.
]]
function Module.wiggle(isOn: () -> boolean, degrees: number, start: number): () -> number
	const elapsed = Module.clock(isOn)
	return function()
		const time = elapsed() - start
		if time < 0 or time > WIGGLE_LENGTH then
			return 0
		end
		const progress = time / WIGGLE_LENGTH
		return degrees * math.sin(progress * WIGGLE_SWINGS * 2 * math.pi) * (1 - progress)
	end
end

--[[
	An offset from `from` to none, sliding in `delay` seconds after `isOn`
	turns true.
]]
function Module.slide(isOn: () -> boolean, from: Vector2, delay: number): () -> UDim2
	const shown = Module.after(isOn, delay)
	const progress = spring(function()
		return if shown() then 1 else 0
	end, SLIDE_PERIOD)
	return function()
		const left = 1 - progress()
		return UDim2.fromOffset(from.X * left, from.Y * left)
	end
end

--[[
	A scale that kicks to `size` and back each time `trigger` changes. Returns
	the scale; call it in a component body.
]]
function Module.kick(trigger: () -> any, size: number): () -> number
	const isKicked = source(false)
	-- Compared, not counted: strict mode runs each effect twice.
	local last = trigger()
	effect(function()
		const value = trigger()
		if value == last then
			return
		end
		last = value
		task.defer(isKicked, true)
		task.delay(KICK_LENGTH, isKicked, false)
	end)
	return spring(function()
		return if isKicked() then size else 1
	end, KICK_LENGTH * 2, POP_DAMPING)
end

--[[
	The node's design position, moved so its anchor sits at its middle. A
	UIScale then grows it in place instead of from a corner.
]]
function Module.centeredPosition(node: Node): UDim2
	const properties = node.Properties
	const size = properties.Size :: UDim2
	const position = (properties.Position or UDim2.new()) :: UDim2
	const anchor = (properties.AnchorPoint or Vector2.zero) :: Vector2
	return position
		+ UDim2.new(
			size.X.Scale * (0.5 - anchor.X),
			size.X.Offset * (0.5 - anchor.X),
			size.Y.Scale * (0.5 - anchor.Y),
			size.Y.Offset * (0.5 - anchor.Y)
		)
end

local function merge(bindings: Bindings, path: string, extra: { [any]: any })
	const binding = bindings[path] or {}
	for key, value in extra do
		if typeof(key) == "number" then
			table.insert(binding, value)
		else
			binding[key] = value
		end
	end
	bindings[path] = binding
end

--[[
	Scales the part at `path` around its middle.
]]
function Module.scaleAt(bindings: Bindings, layout: Node, path: string, scale: () -> number)
	const node = InterfaceLayout.find(layout, path) :: Node
	merge(bindings, path, {
		AnchorPoint = CENTER,
		Position = Module.centeredPosition(node),
		Vide.create("UIScale")({ Scale = scale }),
	})
end

--[[
	Moves the part at `path` by `offset` from its design position.
]]
function Module.offsetAt(bindings: Bindings, layout: Node, path: string, offset: () -> UDim2)
	const node = InterfaceLayout.find(layout, path) :: Node
	const position = (node.Properties.Position or UDim2.new()) :: UDim2
	merge(bindings, path, {
		Position = function()
			return position + offset()
		end,
	})
end

return Module
