--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)

const MANAGERS: { ManagerSharedService.Manager } = {
	{ Key = "Common", Name = "Common", ModelId = 0, Rarity = "Common", Boosts = {}, Weight = 3 },
	{ Key = "Secret", Name = "Secret", ModelId = 0, Rarity = "Secret", Boosts = {}, Weight = 1 },
}

type Row = {
	Case: string,
	Owned: { [string]: number },
	Assigned: { [string]: string },
	Expected: { [string]: string }?,
}

describe("ManagerSharedService", function()
	it.each({
		{ Roll = 0, Expected = "Common" },
		{ Roll = 0.749, Expected = "Common" },
		{ Roll = 0.75, Expected = "Secret" },
		{ Roll = 0.999, Expected = "Secret" },
	} :: { { Roll: number, Expected: string } })(
		"gives $Expected for a roll of $Roll",
		function(row: any)
			expect(ManagerSharedService.pick(MANAGERS, row.Roll).Key).toBe(row.Expected)
		end
	)

	it("shows the chances it rolls with", function()
		expect(ManagerSharedService.chance(MANAGERS, "Common")).toBeCloseTo(0.75)
		expect(ManagerSharedService.chance(MANAGERS, "Secret")).toBeCloseTo(0.25)
	end)

	it.each({
		{
			Case = "replaces who was on the floor",
			Owned = { A = 1, B = 1 },
			Assigned = { ["2"] = "B" },
			Expected = { ["2"] = "A" },
		},
		{
			Case = "moves the only copy from its floor",
			Owned = { A = 1 },
			Assigned = { ["1"] = "A" },
			Expected = { ["2"] = "A" },
		},
		{
			Case = "uses a free copy before moving one",
			Owned = { A = 2 },
			Assigned = { ["1"] = "A" },
			Expected = { ["1"] = "A", ["2"] = "A" },
		},
		{
			Case = "refuses a manager the player lacks",
			Owned = { B = 1 },
			Assigned = {},
			Expected = nil,
		},
	} :: { Row })("assigning A to floor 2 $Case", function(row: Row)
		local saved = { Owned = row.Owned, Assigned = row.Assigned }

		expect(ManagerSharedService.withAssigned(saved, 2, "A")).toEqual(row.Expected)
	end)

	it("repairs saved managers and keeps every owned one", function()
		local saved = ManagerSharedService.normalize({
			Owned = { Old = 2, A = 1, None = 0, Broken = "x" },
			-- More floors than copies: one of them wins.
			Assigned = { ["1"] = "A", ["2"] = "A", ["3"] = "Gone", top = "Old" },
		})

		expect(saved.Owned).toEqual({ Old = 2, A = 1 })
		expect(ManagerSharedService.countFree(saved, "A")).toBe(0)
		expect(ManagerSharedService.countFree(saved, "Old")).toBe(2)
		expect(saved.Assigned["3"]).toBeNil()
	end)
end)
