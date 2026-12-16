--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")

const FactorySimulation = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySimulation"
)

const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const FLOOR = 2
const KEY = "Normal/Madudung"
const STAFF = { "Worker1", "Worker2", "Worker3", "Worker4" }
const STEP_SECONDS = 0.1

local now: number
local slots: number
local sold: { string }
local kept: { [string]: true? }
local simulation: FactorySimulation.Simulation

-- A floor without its display slots: where things stand is the template's.
local function run(seconds: number)
	const stop = now + seconds
	while now < stop do
		now += STEP_SECONDS
		simulation:Step(now)
	end
end

local function hireWorkers()
	for _, button in STAFF do
		simulation:Hire(FLOOR, button)
	end
end

local function countItems(): number
	local count = 0
	for _ in simulation.Items do
		count += 1
	end
	return count
end

describe("FactorySimulation", function()
	beforeEach(function()
		now = 1000
		slots = 6
		sold = {}
		kept = {}
		simulation = FactorySimulation.new({
			GetWorkerSeconds = function()
				return 8
			end,
			GetCarrySeconds = function()
				return 3
			end,
			GetBeltSpeed = function()
				return 10
			end,
			GetSlots = function()
				return slots
			end,
			MakeBrainrot = function()
				return KEY
			end,
			ShouldKeep = function(key)
				return kept[key] == true
			end,
			FloorChanged = function() end,
			ItemChanged = function() end,
			ItemRemoved = function() end,
			Sold = function(item)
				table.insert(sold, item.Key)
			end,
		})
		simulation:AddFloor(FLOOR)
	end)

	it("turns four crafted parts into one brainrot", function()
		for desk = 1, 4 do
			expect(simulation:DropPart(FLOOR, desk)).toBe(true)
			expect(simulation:Craft(FLOOR, desk, now)).toBe(true)
		end

		run(2)

		expect(simulation.Floors[FLOOR].Finished).toEqual({ KEY })
		expect(simulation.Floors[FLOOR].Desks[1].State).toBe("Empty")
	end)

	it("needs all four parts", function()
		for desk = 1, 3 do
			simulation:DropPart(FLOOR, desk)
			simulation:Craft(FLOOR, desk, now)
		end

		run(5)

		expect(simulation.Floors[FLOOR].Finished).toEqual({})
	end)

	it("refuses a second part on a desk, and crafting without one", function()
		simulation:DropPart(FLOOR, 1)

		expect(simulation:DropPart(FLOOR, 1)).toBe(false)
		expect(simulation:Craft(FLOOR, 2, now)).toBe(false)
	end)

	it("stops the workers while the assembly table is full", function()
		hireWorkers()

		run(60)

		expect(#simulation.Floors[FLOOR].Finished).toBe(3)
	end)

	it("sells every brainrot of a staffed floor once, without the player", function()
		hireWorkers()
		simulation:Hire(FLOOR, "Carrier")

		-- The first one takes 8 s to make, about 40 s to travel and sell.
		run(100)

		const made = #sold + countItems()
		expect(#sold >= 5).toBe(true)
		-- Those that are paid for stay a moment, while their customer leaves.
		expect(made >= #sold).toBe(true)
		expect(#sold <= 12).toBe(true)
	end)

	it("keeps a pull worth keeping on the shelf instead of selling it", function()
		kept[KEY] = true
		const item = simulation:Ship(FLOOR, KEY, now)

		run(60)

		expect(sold).toEqual({})
		expect(item.Shelf).toBe(1)
		expect(simulation:Take(item.Id, now)).toBe(item)
	end)

	it("sells a pull worth keeping once the shelf is full", function()
		kept[KEY] = true
		for _ = 1, 6 do
			simulation:Ship(FLOOR, KEY, now)
			run(1)
		end

		run(60)

		expect(#sold).toBe(1)
	end)

	it("pays once for one shipped brainrot and then forgets it", function()
		simulation:Ship(FLOOR, KEY, now)

		run(60)

		expect(sold).toEqual({ KEY })
		expect(countItems()).toBe(0)
	end)

	it("sells nothing the owner took back first", function()
		const item = simulation:Ship(FLOOR, KEY, now)
		run(5)

		expect(simulation:Take(item.Id, now)).toBe(item)
		run(60)

		expect(sold).toEqual({})
		expect(simulation:Take(item.Id, now)).toBeNil()
	end)

	it("lets nobody take a brainrot a customer holds", function()
		const item = simulation:Place(KEY, now) :: FactorySimulation.Item
		run(6)

		expect(item.Slot).toBeNil()
		expect(simulation:Take(item.Id, now)).toBeNil()
	end)

	it("keeps brainrots off a full display until a slot is free", function()
		slots = 1
		simulation:Place(KEY, now)

		expect(simulation:Place(KEY, now)).toBeNil()
		run(6)
		expect(simulation:Place(KEY, now)).never.toBeNil()
	end)

	it("ships no more brainrots than the display has slots for", function()
		slots = 2
		simulation:Ship(FLOOR, KEY, now)
		run(2)
		simulation:Ship(FLOOR, KEY, now)
		run(2)

		expect(simulation:CanShip(FLOOR, now)).toBe(false)
	end)

	it("keeps a display slot for the player while staffed floors fill the rest", function()
		slots = 2
		-- Five staffed floors make more than two slots can show.
		for floor = FLOOR, FLOOR + 4 do
			if floor ~= FLOOR then
				simulation:AddFloor(floor)
			end
			for _, button in STAFF do
				simulation:Hire(floor, button)
			end
			simulation:Hire(floor, "Carrier")
		end
		run(60)

		expect(simulation:CanShip(FLOOR, now)).toBe(true)
	end)

	it("lets a low floor ship while a high floor's brainrot is still on its way down", function()
		simulation:Ship(FLOOR + 8, KEY, now)

		expect(simulation:CanShip(FLOOR, now)).toBe(true)
	end)

	it("spaces brainrots on the main belt and stops shipping when it backs up", function()
		const first = simulation:Ship(FLOOR, KEY, now)
		const second = simulation:Ship(FLOOR, KEY, now)

		expect(second.MainAt - first.MainAt).toBeCloseTo(0.5)
		for _ = 1, 10 do
			simulation:Ship(FLOOR, KEY, now)
		end
		expect(simulation:CanShip(FLOOR, now)).toBe(false)
	end)
end)
