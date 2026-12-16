--!strict

--[[
	One factory running: workers make parts at four desks, four parts become a
	brainrot, carriers put it on the belt, and it goes on display until a
	customer takes it. It holds no instances: FactoryServerService copies what
	changes to the clients, and passes the time in.
]]

const FactoryLayout = require("./FactoryLayout")
const FactorySharedService = require("./FactorySharedService")

-- A floor holds its brainrots on the assembly table, instead of shipping
-- them, while one would wait longer than this for the main belt or find the
-- display full: brainrots waiting on a belt pile up in one spot.
const MAX_MAIN_WAIT = 0.5
-- Carriers leave this many display slots for the player's own brainrots,
-- or a busy factory would never let the player put one back.
const PLAYER_SLOTS = 1
-- Shipping over this many seconds sets how fast customers come.
const SHIP_RATE_WINDOW = 30

const DESK_COUNT = FactorySharedService.DeskCount

-- Material: a part waits to be crafted. Done: the part waits for the others.
export type DeskState = "Empty" | "Material" | "Working" | "Done"
export type Desk = {
	State: DeskState,
	StartedAt: number,
	EndsAt: number,
	ByWorker: boolean,
}
export type Floor = {
	Number: number,
	Desks: { Desk },
	-- Entry keys of finished brainrots on the assembly table, oldest first.
	Finished: { string },
	-- "Worker1" to "Worker4" and "Carrier".
	Hired: { [string]: boolean },
	-- The carrier's trip, and what it holds until it reaches the belt.
	CarryStart: number,
	CarryEnd: number,
	Carried: string?,
}
export type Item = {
	Id: number,
	Key: string,
	-- The floor that made it, or nil for one the player put on display.
	Floor: number?,
	-- The player put it on a belt from their backpack.
	IsPlaced: boolean?,
	Speed: number,
	StartedAt: number,
	MainAt: number,
	ArrivesAt: number,
	Slot: number?,
	-- Its spot on the pickup shelf, where it waits for the player instead of
	-- a customer.
	Shelf: number?,
	ShownAt: number?,
	-- When a customer takes it off the display, and when they pay.
	TakenAt: number?,
	PaidAt: number?,
	IsPaid: boolean,
}
export type Environment = {
	GetWorkerSeconds: (floor: number) -> number,
	GetCarrySeconds: () -> number,
	GetBeltSpeed: () -> number,
	GetSlots: () -> number,
	-- Picks the entry key of a brainrot the floor just finished.
	MakeBrainrot: (floor: number) -> string,
	-- Whether a brainrot from a floor stops on the pickup shelf.
	ShouldKeep: (key: string) -> boolean,
	FloorChanged: (floor: Floor) -> (),
	ItemChanged: (item: Item) -> (),
	ItemRemoved: (item: Item) -> (),
	Sold: (item: Item) -> (),
}

local Simulation = {}
Simulation.__index = Simulation

export type Simulation = typeof(setmetatable(
	{} :: {
		Floors: { [number]: Floor },
		Items: { [number]: Item },
		_Environment: Environment,
		_NextId: number,
		-- When each brainrot booked so far reaches the main belt, in order.
		_MainBookings: { number },
		-- When each brainrot of the last SHIP_RATE_WINDOW seconds shipped.
		_ShippedAt: { number },
	},
	Simulation
))

local Module = {}

function Module.new(environment: Environment): Simulation
	return setmetatable({
		Floors = {},
		Items = {},
		_Environment = environment,
		_NextId = 0,
		_MainBookings = {},
		_ShippedAt = {},
	}, Simulation)
end

function Simulation.AddFloor(self: Simulation, number: number): Floor
	const desks = {}
	for index = 1, DESK_COUNT do
		desks[index] = { State = "Empty" :: DeskState, StartedAt = 0, EndsAt = 0, ByWorker = false }
	end
	const floor: Floor = {
		Number = number,
		Desks = desks,
		Finished = {},
		Hired = {},
		CarryStart = 0,
		CarryEnd = 0,
		Carried = nil,
	}
	self.Floors[number] = floor
	self._Environment.FloorChanged(floor)
	return floor
end

function Simulation.Hire(self: Simulation, number: number, button: string)
	const floor = self.Floors[number]
	floor.Hired[button] = true
	self._Environment.FloorChanged(floor)
end

-- How many brainrots are on their way to the display or on it, carriers'
-- included: each has a slot kept for it.
local function countWaiting(self: Simulation): number
	local count = 0
	for _, item in self.Items do
		if not item.PaidAt and not item.Shelf then
			count += 1
		end
	end
	for _, floor in self.Floors do
		if floor.Carried then
			count += 1
		end
	end
	return count
end

-- The first time from reachesMain on that keeps a belt spacing from every
-- booking, so brainrots from low floors fill gaps between high floors' ones.
local function mainBeltTime(self: Simulation, reachesMain: number, now: number): number
	const gap = FactorySharedService.BeltSpacing / self._Environment.GetBeltSpeed()
	const bookings = self._MainBookings
	while bookings[1] and bookings[1] < now - gap do
		table.remove(bookings, 1)
	end
	local time = reachesMain
	for _, booked in bookings do
		if booked > time - gap and booked < time + gap then
			time = booked + gap
		end
	end
	return time
end

--[[
	Whether the belts have room for one more from the floor.
]]
function Simulation.CanShip(self: Simulation, number: number, now: number): boolean
	const speed = self._Environment.GetBeltSpeed()
	const reachesMain = now + FactoryLayout.floorBeltSeconds(number, speed)
	return mainBeltTime(self, reachesMain, now) - reachesMain < MAX_MAIN_WAIT
		and countWaiting(self) < self._Environment.GetSlots()
end

--[[
	Puts a finished brainrot on the floor's belt.
]]
function Simulation.Ship(self: Simulation, number: number, key: string, now: number): Item
	const speed = self._Environment.GetBeltSpeed()
	const mainAt = mainBeltTime(self, now + FactoryLayout.floorBeltSeconds(number, speed), now)
	const bookings = self._MainBookings
	local index = #bookings + 1
	while index > 1 and bookings[index - 1] > mainAt do
		index -= 1
	end
	table.insert(bookings, index, mainAt)
	while self._ShippedAt[1] and self._ShippedAt[1] < now - SHIP_RATE_WINDOW do
		table.remove(self._ShippedAt, 1)
	end
	table.insert(self._ShippedAt, now)
	self._NextId += 1
	const item: Item = {
		Id = self._NextId,
		Key = key,
		Floor = number,
		Speed = speed,
		StartedAt = now,
		MainAt = mainAt,
		ArrivesAt = mainAt + FactoryLayout.mainBeltSeconds(speed),
		IsPaid = false,
	}
	self.Items[item.Id] = item
	self._Environment.ItemChanged(item)
	return item
end

local function freeSlot(self: Simulation): number?
	const used = {}
	for _, item in self.Items do
		if item.Slot then
			used[item.Slot] = true
		end
	end
	for slot = 1, self._Environment.GetSlots() do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

local function freeShelf(self: Simulation): number?
	const used = {}
	for _, item in self.Items do
		if item.Shelf then
			used[item.Shelf] = true
		end
	end
	for spot = 1, FactoryLayout.ShelfCount do
		if not used[spot] then
			return spot
		end
	end
	return nil
end

-- Brainrots shipped a second lately, or 0 before a full window has passed.
local function shipRate(self: Simulation, now: number): number
	const oldest = self._ShippedAt[1]
	const span = if oldest then now - oldest else 0
	return if span > 0 then #self._ShippedAt / math.max(span, SHIP_RATE_WINDOW / 2) else 0
end

local function show(self: Simulation, item: Item, slot: number, now: number)
	item.Slot = slot
	item.ShownAt = now
	item.TakenAt = now
		+ FactorySharedService.getBrowseSeconds(item.Key)
			* FactorySharedService.getBrowseShare(shipRate(self, now), self._Environment.GetSlots())
	self._Environment.ItemChanged(item)
end

--[[
	Puts a brainrot straight on display. Returns nil without a free slot.
]]
function Simulation.Place(self: Simulation, key: string, now: number): Item?
	-- Brainrots on their way already have a slot each.
	const slot = if countWaiting(self) < self._Environment.GetSlots() then freeSlot(self) else nil
	if not slot then
		return nil
	end
	self._NextId += 1
	const item: Item = {
		Id = self._NextId,
		Key = key,
		Speed = self._Environment.GetBeltSpeed(),
		StartedAt = now,
		MainAt = now,
		ArrivesAt = now,
		IsPaid = false,
	}
	self.Items[item.Id] = item
	show(self, item, slot, now)
	return item
end

--[[
	Whether the brainrot is still the factory's: on a belt or on display, with
	no customer holding it.
]]
function Simulation.IsAvailable(_self: Simulation, item: Item, now: number): boolean
	return item.TakenAt == nil or now < item.TakenAt
end

--[[
	Takes a brainrot off a belt or the display, for its owner or a thief.
	Returns nil once a customer has it.
]]
function Simulation.Take(self: Simulation, id: number, now: number): Item?
	const item = self.Items[id]
	if not item or not self:IsAvailable(item, now) then
		return nil
	end
	self.Items[id] = nil
	self._Environment.ItemRemoved(item)
	return item
end

local function startDesk(desk: Desk, now: number, seconds: number, byWorker: boolean)
	desk.State = "Working"
	desk.StartedAt = now
	desk.EndsAt = now + seconds
	desk.ByWorker = byWorker
end

--[[
	The player puts a part on a desk. Returns whether it was empty.
]]
function Simulation.DropPart(self: Simulation, number: number, index: number): boolean
	const floor = self.Floors[number]
	const desk = if floor then floor.Desks[index] else nil
	if not desk or desk.State ~= "Empty" then
		return false
	end
	desk.State = "Material"
	self._Environment.FloorChanged(floor)
	return true
end

--[[
	The player starts crafting the part on a desk.
]]
function Simulation.Craft(self: Simulation, number: number, index: number, now: number): boolean
	const floor = self.Floors[number]
	const desk = if floor then floor.Desks[index] else nil
	if not desk or desk.State ~= "Material" then
		return false
	end
	startDesk(desk, now, FactorySharedService.PlayerCraftSeconds, false)
	self._Environment.FloorChanged(floor)
	return true
end

--[[
	Takes the oldest finished brainrot off the floor's assembly table.
]]
function Simulation.TakeFinished(self: Simulation, number: number): string?
	const floor = self.Floors[number]
	if not floor or #floor.Finished == 0 then
		return nil
	end
	const key = table.remove(floor.Finished, 1)
	self._Environment.FloorChanged(floor)
	return key
end

local function runFloor(self: Simulation, floor: Floor, now: number)
	local hasChanged = false
	local doneCount = 0
	for index, desk in floor.Desks do
		if desk.State == "Working" and now >= desk.EndsAt then
			desk.State = "Done"
			hasChanged = true
		end
		if
			floor.Hired[`Worker{index}`]
			and (desk.State == "Empty" or desk.State == "Material")
			and #floor.Finished < FactorySharedService.StackLimit
		then
			startDesk(desk, now, self._Environment.GetWorkerSeconds(floor.Number), true)
			hasChanged = true
		end
		if desk.State == "Done" then
			doneCount += 1
		end
	end
	if doneCount == DESK_COUNT and #floor.Finished < FactorySharedService.StackLimit then
		for _, desk in floor.Desks do
			desk.State = "Empty"
		end
		table.insert(floor.Finished, self._Environment.MakeBrainrot(floor.Number))
		hasChanged = true
	end

	-- The brainrot goes on the belt halfway through the trip.
	if floor.Carried and now >= (floor.CarryStart + floor.CarryEnd) / 2 then
		self:Ship(floor.Number, floor.Carried, now)
		floor.Carried = nil
		hasChanged = true
	end
	if
		floor.Hired.Carrier
		and not floor.Carried
		and now >= floor.CarryEnd
		and #floor.Finished > 0
		and self:CanShip(floor.Number, now)
		and countWaiting(self) < self._Environment.GetSlots() - PLAYER_SLOTS
	then
		floor.Carried = table.remove(floor.Finished, 1)
		floor.CarryStart = now
		floor.CarryEnd = now + self._Environment.GetCarrySeconds()
		hasChanged = true
	end
	if hasChanged then
		self._Environment.FloorChanged(floor)
	end
end

local function runItem(self: Simulation, item: Item, now: number)
	const takenAt = item.TakenAt
	if item.Shelf then
		return
	elseif not takenAt then
		if now >= item.ArrivesAt then
			const shelf = if item.Floor
					and not item.IsPlaced
					and self._Environment.ShouldKeep(item.Key)
				then freeShelf(self)
				else nil
			if shelf then
				item.Shelf = shelf
				item.ShownAt = now
				self._Environment.ItemChanged(item)
				return
			end
			const slot = freeSlot(self)
			if slot then
				show(self, item, slot, now)
			end
		end
	elseif not item.PaidAt then
		if now >= takenAt then
			item.Slot = nil
			item.PaidAt = now + FactorySharedService.CheckoutSeconds
			self._Environment.ItemChanged(item)
		end
	elseif not item.IsPaid then
		if now >= item.PaidAt then
			item.IsPaid = true
			self._Environment.Sold(item)
		end
	elseif now >= item.PaidAt + FactorySharedService.LeaveSeconds then
		self.Items[item.Id] = nil
		self._Environment.ItemRemoved(item)
	end
end

--[[
	Runs everything that is due by now. Call it several times a second.
]]
function Simulation.Step(self: Simulation, now: number)
	for _, floor in self.Floors do
		runFloor(self, floor, now)
	end
	for _, item in self.Items do
		runItem(self, item, now)
	end
end

return Module
