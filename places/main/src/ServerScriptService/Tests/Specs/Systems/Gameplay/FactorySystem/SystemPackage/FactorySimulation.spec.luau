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
const TOKEN = "Token"
const STAFF = { "Worker1", "Worker2", "Worker3", "Worker4" }
const STEP_SECONDS = 0.1

local now: number
local slots: number
local sold: { string }
local delivered: number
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

-- A brainrot the player puts on a belt, so it goes on display.
local function placeOnBelt(): FactorySimulation.Item
	const item = simulation:Ship(FLOOR, KEY, now)
	item.IsPlaced = true
	return item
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
		delivered = 0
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
			Make = function()
				return TOKEN
			end,
			Delivered = function()
				delivered += 1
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

	it("turns four crafted parts into one token", function()
		for desk = 1, 4 do
			expect(simulation:DropPart(FLOOR, desk)).toBe(true)
			expect(simulation:Craft(FLOOR, desk, now)).toBe(true)
		end

		run(2)

		expect(simulation.Floors[FLOOR].Finished).toEqual({ TOKEN })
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

	it("delivers every token of a staffed floor once, without the player", function()
		hireWorkers()
		simulation:Hire(FLOOR, "Carrier")

		-- The first one takes 8 s to make and a few seconds to travel.
		run(100)

		expect(delivered >= 8).toBe(true)
		expect(delivered <= 13).toBe(true)
		expect(sold).toEqual({})
	end)

	it("pays once for a brainrot put on a belt and then forgets it", function()
		placeOnBelt()

		run(60)

		expect(sold).toEqual({ KEY })
		expect(countItems()).toBe(0)
	end)

	it("sells nothing the owner took back first", function()
		const item = placeOnBelt()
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

	it("leaves the display to the player while staffed floors make tokens", function()
		slots = 1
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

		expect(simulation:Place(KEY, now)).never.toBeNil()
	end)

	it("lets a low floor ship while a high floor's token is still on its way down", function()
		simulation:Ship(FLOOR + 8, KEY, now)

		expect(simulation:CanShip(FLOOR, now)).toBe(true)
	end)

	it("spaces tokens on the main belt and stops shipping when it backs up", function()
		const first = simulation:Ship(FLOOR, KEY, now)
		const second = simulation:Ship(FLOOR, KEY, now)

		expect(second.MainAt - first.MainAt).toBeCloseTo(0.5)
		for _ = 1, 10 do
			simulation:Ship(FLOOR, KEY, now)
		end
		expect(simulation:CanShip(FLOOR, now)).toBe(false)
	end)
end)
