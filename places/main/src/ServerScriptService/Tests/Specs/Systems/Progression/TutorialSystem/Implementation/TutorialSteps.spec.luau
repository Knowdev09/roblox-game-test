--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const TutorialSteps = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/Implementation/TutorialSteps"
)

const STAFF = {
	["2/Worker1"] = true,
	["2/Worker2"] = true,
	["2/Worker3"] = true,
	["2/Worker4"] = true,
	["2/Carrier"] = true,
}

local function facts(changes: { [string]: any }): TutorialSteps.Facts
	const new: any = {
		Rebirths = 0,
		IsBuilt = false,
		TotalEarned = 0,
		Hired = {},
		HasManager = false,
	}
	for key, value in changes do
		new[key] = value
	end
	return new
end

local function view(changes: { [string]: any }): TutorialSteps.View
	const new: any = {
		Floor = 2,
		Cash = 0,
		TotalEarned = 0,
		Desks = { "Empty", "Empty", "Empty", "Empty" },
		HasFinished = false,
		Hired = {},
	}
	for key, value in changes do
		new[key] = value
	end
	return new
end

describe("TutorialSteps", function()
	it("finishes each step only by what it asks for", function()
		const done: { { [string]: any } } = {
			{ IsBuilt = true },
			{ Action = "GoToFloor", Argument = 2 },
			{ Action = "Ship" },
			{ Hired = { ["2/Worker1"] = true } },
			{ TotalEarned = 1_000 },
			{ Hired = STAFF },
			{ HasManager = true },
		}
		const notDone: { { [string]: any } } = {
			{},
			{ Action = "GoToFloor", Argument = 0 },
			{ Action = "Craft" },
			{},
			{ TotalEarned = 999 },
			{ Hired = { ["2/Worker1"] = true, ["2/Carrier"] = true } },
			{},
		}
		const wrong = {}
		for step = 1, TutorialSteps.Count do
			if not TutorialSteps.isDone(step, facts(done[step])) then
				table.insert(wrong, `{step} should be done`)
			end
			if TutorialSteps.isDone(step, facts(notDone[step])) then
				table.insert(wrong, `{step} should not be done`)
			end
		end

		expect(wrong).toEqual({})
	end)

	it("skips every step for a player who rebirthed", function()
		for step = 1, TutorialSteps.Count do
			expect(TutorialSteps.isDone(step, facts({ Rebirths = 1 }))).toBe(true)
		end
	end)

	it("leads through crafting a brainrot by hand", function()
		const allMaterial = { "Material", "Material", "Material", "Material" }
		const cases: { { View: { [string]: any }, Target: string } } = {
			{ View = { Floor = 1 }, Target = "Elevator" },
			{ View = {}, Target = "Toolbox" },
			{
				View = { Carried = "Part", Desks = { "Done", "Empty", "Empty", "Empty" } },
				Target = "Desk2",
			},
			{ View = { Carried = "Part", Desks = allMaterial }, Target = "Toolbox" },
			{ View = { Desks = { "Done", "Material", "Empty", "Empty" } }, Target = "Desk2" },
			{ View = { HasFinished = true }, Target = "Assembly" },
			{ View = { Carried = "Normal/Madudung" }, Target = "Belt" },
		}
		const targets, expected = {}, {}
		for _, case in cases do
			table.insert(targets, TutorialSteps.getGuide(3, view(case.View)).Target :: string)
			table.insert(expected, case.Target)
		end

		expect(targets).toEqual(expected)
	end)

	it("points at a hire button only once the player can pay", function()
		const poor = TutorialSteps.getGuide(6, view({ Hired = { Worker1 = true } }))
		const rich = TutorialSteps.getGuide(6, view({ Hired = { Worker1 = true }, Cash = 1_000 }))

		expect(poor.Target).toBeNil()
		expect(rich.Target).toBe("Worker2")
	end)
end)
