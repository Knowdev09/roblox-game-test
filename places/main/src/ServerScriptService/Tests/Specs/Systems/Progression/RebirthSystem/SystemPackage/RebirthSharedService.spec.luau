--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const RebirthSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthSharedService"
)

-- A fixture: 1000 for the first rebirth, each next one 2.5 times the last.
const RULES: RebirthSharedService.Settings = {
	BaseCost = 1000,
	CostGrowth = 2.5,
	StarterCash = 0,
}

type Row = {
	Rebirths: number,
	Expected: number,
}

describe("RebirthSharedService", function()
	it.each({
		{ Rebirths = 0, Expected = 1000 },
		{ Rebirths = 1, Expected = 2500 },
		{ Rebirths = 3, Expected = 15625 },
		-- 97656.25 rounds down to whole cash.
		{ Rebirths = 5, Expected = 97656 },
	} :: { Row })("costs $Expected after $Rebirths rebirths", function(row: Row)
		local cost = RebirthSharedService.getCost(row.Rebirths, RULES)

		expect(cost).toBe(row.Expected)
	end)
end)
