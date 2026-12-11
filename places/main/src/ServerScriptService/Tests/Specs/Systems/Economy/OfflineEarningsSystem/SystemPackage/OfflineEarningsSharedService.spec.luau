--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const OfflineEarningsSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/OfflineEarningsSystem/SystemPackage/OfflineEarningsSharedService"
)

-- A fixture: half of income, for at most 1000 seconds, after at least 60.
const RULES: OfflineEarningsSharedService.Settings = {
	Rate = 0.5,
	MaxSeconds = 1000,
	MinimumSeconds = 60,
}

type Row = {
	Away: number,
	Income: number,
	Expected: number,
}

describe("OfflineEarningsSharedService", function()
	it.each({
		{ Away = 59, Income = 10, Expected = 0 },
		{ Away = 60, Income = 10, Expected = 300 },
		{ Away = 1000, Income = 10, Expected = 5000 },
		-- Capped at MaxSeconds.
		{ Away = 99999, Income = 10, Expected = 5000 },
		{ Away = 500, Income = 0, Expected = 0 },
		-- Rounds down to whole cash.
		{ Away = 61, Income = 1, Expected = 30 },
	} :: { Row })("pays $Expected for $Away s away at $Income/s", function(row: Row)
		local earned = OfflineEarningsSharedService.calculate(row.Away, row.Income, RULES)

		expect(earned).toBe(row.Expected)
	end)
end)
