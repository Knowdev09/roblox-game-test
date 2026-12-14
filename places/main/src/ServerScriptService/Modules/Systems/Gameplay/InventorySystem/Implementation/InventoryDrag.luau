--!strict

--[[
	Picking up an item, the tilted ghost that follows the pointer, and letting
	go. It knows nothing about the inventory: the screen says what is under
	the pointer and what a drop does.

	Positions are absolute pixels, as in AbsolutePosition and InputObject.
]]

const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const cleanup = Vide.cleanup
const source = Vide.source
const spring = Vide.spring

const MOUSE_START_PIXELS = 6
const TOUCH_HOLD_SECONDS = 0.18
-- A finger that moves this far before the hold is up is scrolling.
const TOUCH_SCROLL_PIXELS = 10
-- A button's click can arrive just after the drop that ended on it.
const CLICK_IGNORE_SECONDS = 0.1

const PICK_UP_TILT = 30
const MINIMUM_TILT = 25
const MAXIMUM_TILT = 40
const PICK_UP_SECONDS = 0.15
-- Sideways speed, in design pixels a second, that adds one degree of tilt.
const TILT_SPEED = 60
-- Slower than this the ghost keeps leaning the way it last moved.
const TURN_SPEED = 120
const SPEED_SMOOTHING_SECONDS = 0.06

const PICKED_UP_SCALE = 1.15
const FOLLOW_PERIOD = 0.08
const FLIGHT_SECONDS = 0.2
const SCALE_DAMPING = 0.6

-- An item being dragged, from its hotbar slot or, without one, the grid.
export type Item = { Key: string, Slot: number? }
export type Props = {
	-- Design pixels to real pixels.
	Scale: () -> number,
	IsReducedMotion: () -> boolean,
	-- What a drop at the point would hit: a slot's number, WindowTarget or nil.
	FindTarget: (point: Vector2, item: Item) -> number?,
	-- Where an item sits, or nil when it isn't visible.
	FindHome: (item: Item) -> GuiObject?,
	PickedUp: (item: Item) -> (),
	-- Applies a drop. Returns where the ghost lands, or nil to let it shrink
	-- away, and false for a drop that does nothing.
	Dropped: (item: Item, target: number?) -> (boolean, GuiObject?),
	-- Runs when the ghost of a drop has landed.
	Landed: (item: Item, target: number) -> (),
}

type Press = {
	Item: Item,
	Input: InputObject,
	Start: Vector2,
	IsTouch: boolean,
}

-- The ghost's way to where it lands. Only a drop overshoots its size.
type Flight = {
	From: Vector2,
	To: Vector2,
	FromScale: number,
	ToScale: number,
	CanOvershoot: boolean,
}

local Module = {}

Module.WindowTarget = 0

local function pointOf(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function centerOf(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2
end

--[[
	Call it inside a vide scope; everything it connects ends with the scope.
]]
function Module.new(props: Props)
	const current = source(nil :: Item?)
	const target = source(nil :: number?)
	-- The ghost's item. It outlasts the drag by the flight to its place.
	const ghostItem = source(nil :: Item?)
	const landing = source(nil :: number?)
	const pointer = source(Vector2.zero)
	const flight = source(nil :: Flight?)
	const tiltGoal = source(0)
	const scaleGoal = source(1)
	const flightGoal = source(0)

	const follow = spring(pointer, FOLLOW_PERIOD)
	const tilt = spring(tiltGoal, PICK_UP_SECONDS)
	const scale = spring(scaleGoal, FLIGHT_SECONDS, SCALE_DAMPING)
	const progress = spring(flightGoal, FLIGHT_SECONDS)

	local press: Press? = nil
	local isGamepad = false
	local tiltConnection: RBXScriptConnection? = nil
	local dragCount = 0
	local lastEnded = 0

	local function stopTilting()
		if tiltConnection then
			tiltConnection:Disconnect()
			tiltConnection = nil
		end
	end

	-- Leans the ghost with its sideways speed, while it is being dragged.
	local function startTilting(firstDirection: number)
		local direction = firstDirection
		local speed = 0
		local lastX = pointer().X
		const started = os.clock()
		tiltConnection = RunService.Heartbeat:Connect(function(deltaTime: number)
			const x = pointer().X
			const instant = (x - lastX) / deltaTime / props.Scale()
			lastX = x
			speed += (instant - speed) * math.min(deltaTime / SPEED_SMOOTHING_SECONDS, 1)
			if math.abs(speed) > TURN_SPEED then
				direction = math.sign(speed)
			end
			const lean = if os.clock() - started < PICK_UP_SECONDS
				then PICK_UP_TILT
				else math.clamp(
					MINIMUM_TILT + math.abs(speed) / TILT_SPEED,
					MINIMUM_TILT,
					MAXIMUM_TILT
				)
			-- Whole degrees, so a still ghost writes nothing.
			tiltGoal(direction * math.round(lean))
		end)
	end

	local function movePointer(point: Vector2)
		const item = current()
		if item then
			pointer(point)
			target(props.FindTarget(point, item))
		end
	end

	local function start(item: Item, from: Vector2, point: Vector2)
		press = nil
		dragCount += 1
		const home = props.FindHome(item)
		flight(nil)
		landing(nil)
		pointer(point)
		follow(if home then centerOf(home) else point)
		tiltGoal(0)
		tilt(0)
		scale(1)
		if props.IsReducedMotion() then
			scaleGoal(1)
		else
			scaleGoal(PICKED_UP_SCALE)
			const direction = if point.X < from.X then -1 else 1
			tiltGoal(direction * PICK_UP_TILT)
			startTilting(direction)
		end
		ghostItem(item)
		current(item)
		target(props.FindTarget(point, item))
		props.PickedUp(item)
	end

	-- Flies the ghost to a place, or shrinks it away without one.
	local function finish(item: Item, place: GuiObject?, landedTarget: number?)
		stopTilting()
		const drag = dragCount
		const from = follow()
		const hasFlight = not props.IsReducedMotion()
		current(nil)
		target(nil)
		landing(landedTarget)
		isGamepad = false
		lastEnded = os.clock()

		flightGoal(0)
		progress(0)
		const toScale = if place then 1 else 0
		flight({
			From = from,
			To = if place then centerOf(place) else from,
			FromScale = scale(),
			ToScale = toScale,
			CanOvershoot = place ~= nil and landedTarget ~= nil,
		})
		flightGoal(1)
		tiltGoal(0)
		scaleGoal(toScale)

		local function land()
			-- A new drag may have taken the ghost over.
			if drag == dragCount then
				ghostItem(nil)
				landing(nil)
				flight(nil)
				if landedTarget then
					props.Landed(item, landedTarget)
				end
			end
		end
		if hasFlight then
			task.delay(FLIGHT_SECONDS, land)
		else
			land()
		end
	end

	--[[
		Ends the drag with nothing changed.
	]]
	local function cancel()
		press = nil
		const item = current()
		if item then
			finish(item, props.FindHome(item), nil)
		end
	end

	local function drop()
		const item = current()
		if not item then
			return
		end
		const dropTarget = target()
		const isAccepted, place = props.Dropped(item, dropTarget)
		if isAccepted then
			finish(item, place, dropTarget)
		else
			finish(item, props.FindHome(item), nil)
		end
	end

	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
	end

	-- The finger or button the running drag or press belongs to.
	local activeInput: InputObject? = nil
	local isTouchDrag = false

	cleanup(UserInputService.InputChanged:Connect(function(input: InputObject)
		if not activeInput or not isPointer(input) then
			return
		end
		if isTouchDrag ~= (input.UserInputType == Enum.UserInputType.Touch) then
			return
		end
		if isTouchDrag and input ~= activeInput then
			return
		end
		const point = pointOf(input)
		const pressed = press
		if not pressed then
			movePointer(point)
			return
		end
		const moved = (point - pressed.Start).Magnitude
		if pressed.IsTouch then
			if moved > TOUCH_SCROLL_PIXELS then
				press = nil
			end
		elseif moved >= MOUSE_START_PIXELS then
			start(pressed.Item, pressed.Start, point)
		end
	end))

	cleanup(UserInputService.InputEnded:Connect(function(input: InputObject)
		const isOurs = if isTouchDrag
			then input == activeInput
			else input.UserInputType == Enum.UserInputType.MouseButton1
		if activeInput and isOurs then
			activeInput = nil
			press = nil
			if not isGamepad then
				drop()
			end
		end
	end))
	cleanup(UserInputService.WindowFocusReleased:Connect(cancel))
	cleanup(stopTilting)

	--[[
		A mouse button or finger went down on an item. It becomes a drag once
		the mouse moves or the finger holds still.
	]]
	local function pressItem(input: InputObject, item: Item)
		const isTouch = input.UserInputType == Enum.UserInputType.Touch
		if
			current() or (not isTouch and input.UserInputType ~= Enum.UserInputType.MouseButton1)
		then
			return
		end
		const pressed: Press = {
			Item = item,
			Input = input,
			Start = pointOf(input),
			IsTouch = isTouch,
		}
		press = pressed
		activeInput = input
		isTouchDrag = isTouch
		if isTouch then
			task.delay(TOUCH_HOLD_SECONDS, function()
				if press == pressed then
					start(item, pressed.Start, pointOf(input))
				end
			end)
		end
	end

	return {
		-- The item being dragged, or nil.
		Current = current,
		-- What a drop would hit now: a slot's number, WindowTarget or nil.
		Target = target,
		-- The slot a dropped ghost is still flying to, or nil.
		Landing = landing,
		GhostItem = ghostItem,
		GhostPosition = function(): Vector2
			const path = flight()
			return if path then path.From:Lerp(path.To, progress()) else follow()
		end,
		GhostTilt = tilt,
		GhostScale = function(): number
			const path = flight()
			return if path and not path.CanOvershoot
				then path.FromScale + (path.ToScale - path.FromScale) * progress()
				else scale()
		end,

		Press = pressItem,
		Cancel = cancel,
		Drop = drop,
		--[[
			Picks an item up for a gamepad, which moves it with MoveTo.
		]]
		PickUp = function(item: Item, point: Vector2)
			if not current() then
				start(item, point, point)
				isGamepad = true
			end
		end,
		MoveTo = function(object: GuiObject)
			if isGamepad then
				movePointer(centerOf(object))
			end
		end,
		IsGamepad = function(): boolean
			return isGamepad
		end,
		-- Whether a click belongs to the drag that just ended.
		OwnsClick = function(): boolean
			return (current() ~= nil and not isGamepad)
				or os.clock() - lastEnded < CLICK_IGNORE_SECONDS
		end,
	}
end

export type Drag = typeof(Module.new(nil :: any))

return Module
