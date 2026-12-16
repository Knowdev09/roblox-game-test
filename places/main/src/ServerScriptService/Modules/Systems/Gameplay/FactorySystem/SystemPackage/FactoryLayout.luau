--!strict

--[[
	Where everything in a factory is, in studs from its plot's pivot: X along
	the building, Y up, Z away from the road. The points follow the models in
	ReplicatedStorage.PlotModels: change both together.
]]

const FactorySharedService = require("./FactorySharedService")

local Module = {}

Module.FloorHeight = 20
-- The height people stand at, above a floor's own zero.
const SURFACE = 1.5
const DISPLAY_SURFACE = 1.2

const BELT_HEIGHT = 4.7
const BELT_START_X = 44
const TUBE_X = -40
const BELT_Z = 46
const TUBE_Z = 26
const BELT_STUDS = BELT_START_X - TUBE_X + BELT_Z - TUBE_Z
const DROP_SPEED = 30
const MAIN_END_Z = -36
const LANDING = Vector3.new(TUBE_X, 1.4, -40)
-- A brainrot jumps from the belt's end to its display slot.
const JUMP_SECONDS = 0.45
const JUMP_HEIGHT = 3
const MAIN_STUDS = TUBE_Z
	- MAIN_END_Z
	+ (LANDING - Vector3.new(TUBE_X, BELT_HEIGHT, MAIN_END_Z)).Magnitude

Module.Landing = LANDING
Module.JumpSeconds = JUMP_SECONDS
Module.Toolbox = Vector3.new(-47, SURFACE, 69)
Module.Assembly = Vector3.new(42, SURFACE, 66)
Module.AssemblyTop = Vector3.new(48, 5.2, 68)
Module.BeltStart = Vector3.new(BELT_START_X, SURFACE, 48.5)
Module.Manager = Vector3.new(-18, SURFACE, 34)
-- Where a ride to the headquarters ends, and where one starts.
Module.Elevator = Vector3.new(0, SURFACE, 66)
Module.ElevatorCabin = Vector3.new(0, SURFACE, 74)
Module.FloorElevator = Vector3.new(42, SURFACE, 30.5)
Module.DisplayEntrance = Vector3.new(0, DISPLAY_SURFACE, -80)
Module.MutationMachine = Vector3.new(-22, SURFACE, 46)
Module.PrizeWheel = Vector3.new(-50, SURFACE, 52)
Module.CapsuleMachines = { Vector3.new(-52.9, SURFACE, 36.2), Vector3.new(-52.9, SURFACE, 41.7) }
Module.Counter = Vector3.new(33, DISPLAY_SURFACE, -67)
Module.StreetSide = Vector3.new(0, DISPLAY_SURFACE, -98)

const DESK_X = { -36, -14, 8, 30 }
-- Along the display room's back wall: the pickup shelf next to where the belt
-- ends, then the podiums.
const BACK_WALL_Z = -37
const SHELF_X = -33
const PODIUM_X = -4
const SHELF_GAP = 4.5
const PODIUM_GAP = 6.4
Module.ShelfCount = 5
Module.PodiumHeight = 2

--[[
	Where a brainrot on the pickup shelf stands. Spot 1 to ShelfCount.
]]
function Module.shelf(index: number): Vector3
	return Vector3.new(SHELF_X + (index - 1) * SHELF_GAP, 1.4, BACK_WALL_Z)
end

--[[
	The top of a podium, where its brainrot stands.
]]
function Module.podium(index: number): Vector3
	return Vector3.new(PODIUM_X + (index - 1) * PODIUM_GAP, 1.4 + Module.PodiumHeight, BACK_WALL_Z)
end

--[[
	How high a floor's zero is above the plot's.
]]
function Module.floorOffset(floor: number): Vector3
	return Vector3.yAxis * (Module.FloorHeight * (floor - 1))
end

--[[
	The floor a height above the plot's pivot belongs to.
]]
function Module.floorAt(height: number): number
	return math.max(1, height // Module.FloorHeight + 1)
end

--[[
	Where a desk's worker stands.
]]
function Module.deskSpot(desk: number): Vector3
	return Vector3.new(DESK_X[desk], SURFACE, 68.8)
end

--[[
	The middle of a desk's top.
]]
function Module.deskTop(desk: number): Vector3
	return Vector3.new(DESK_X[desk], 5.2, 72.6)
end

-- The display has 4 sections of 6 slots, the template's own places.
const slots: { Vector3 } = {}

--[[
	A display slot's surface. Slot 1 to 24.
]]
function Module.slot(index: number): Vector3
	if #slots == 0 then
		const models = game:GetService("ReplicatedStorage"):FindFirstChild("PlotModels") :: any
		const template = models.PlotTemplate :: Model
		const pivot = template:GetPivot()
		for number = 1, FactorySharedService.MaxSlots do
			const part = (template :: any).DisplayRoom.Display.Slots[`Slot{number}`] :: BasePart
			slots[number] = pivot:PointToObjectSpace(part.Position)
		end
	end
	return slots[index]
end

--[[
	Seconds from a floor's belt to the start of the main belt, in front of the
	headquarters.
]]
function Module.floorBeltSeconds(floor: number, speed: number): number
	return BELT_STUDS / speed + Module.FloorHeight * (floor - 1) / DROP_SPEED
end

--[[
	Seconds from the start of the main belt to the display room.
]]
function Module.mainBeltSeconds(speed: number): number
	return MAIN_STUDS / speed
end

--[[
	Where a brainrot is after riding a floor's belt for this long. It waits at
	the end until the main belt takes it.
]]
function Module.floorBeltPoint(floor: number, speed: number, seconds: number): Vector3
	const offset = Module.floorOffset(floor)
	local studs = math.max(seconds, 0) * speed
	if studs < BELT_START_X - TUBE_X then
		return offset + Vector3.new(BELT_START_X - studs, BELT_HEIGHT, BELT_Z)
	end
	studs -= BELT_START_X - TUBE_X
	if studs < BELT_Z - TUBE_Z then
		return offset + Vector3.new(TUBE_X, BELT_HEIGHT, BELT_Z - studs)
	end
	const fallen = math.min((seconds - BELT_STUDS / speed) * DROP_SPEED, offset.Y)
	return Vector3.new(TUBE_X, offset.Y - fallen + BELT_HEIGHT, TUBE_Z)
end

--[[
	Where a brainrot is after riding the main belt for this long.
]]
function Module.mainBeltPoint(speed: number, seconds: number): Vector3
	const studs = math.max(seconds, 0) * speed
	const flat = TUBE_Z - MAIN_END_Z
	if studs < flat then
		return Vector3.new(TUBE_X, BELT_HEIGHT, TUBE_Z - studs)
	end
	const slideStart = Vector3.new(TUBE_X, BELT_HEIGHT, MAIN_END_Z)
	return slideStart:Lerp(LANDING, math.min((studs - flat) / (MAIN_STUDS - flat), 1))
end

export type ItemTimes = {
	Floor: number?,
	Speed: number,
	StartedAt: number,
	MainAt: number,
	Slot: number?,
	Shelf: number?,
	ShownAt: number?,
}

--[[
	Where a brainrot on its way to the display or the shelf, or on it, is.
]]
function Module.itemPoint(item: ItemTimes, now: number): Vector3
	if item.Slot or item.Shelf then
		const slot = if item.Shelf
			then Module.shelf(item.Shelf)
			else Module.slot(item.Slot :: number)
		const jumped = if item.ShownAt then (now - item.ShownAt) / JUMP_SECONDS else 1
		-- Only brainrots from a floor arrive by belt.
		if not item.Floor or jumped >= 1 then
			return slot
		end
		const alpha = math.max(jumped, 0)
		return LANDING:Lerp(slot, alpha) + Vector3.yAxis * JUMP_HEIGHT * 4 * alpha * (1 - alpha)
	elseif now >= item.MainAt then
		return Module.mainBeltPoint(item.Speed, now - item.MainAt)
	end
	return Module.floorBeltPoint(item.Floor or 1, item.Speed, now - item.StartedAt)
end

return Module
