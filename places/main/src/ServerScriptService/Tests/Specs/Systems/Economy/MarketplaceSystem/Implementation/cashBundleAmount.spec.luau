--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const cashBundleAmount = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/cashBundleAmount"
)

const BUNDLE = { Minutes = 5, MinimumCash = 1000 }

type Row = { Case: string, Income: number, Rebirths: number, Expected: number }

describe("cashBundleAmount", function()
	it.each({
		{ Case = "the minimum without income", Income = 0, Rebirths = 0, Expected = 1000 },
		{ Case = "a minimum grown by rebirths", Income = 0, Rebirths = 3, Expected = 8000 },
		-- 5 minutes at 100 a second.
		{ Case = "its minutes of income", Income = 100, Rebirths = 3, Expected = 30000 },
	} :: { Row })("gives $Case", function(row: Row)
		expect(cashBundleAmount(BUNDLE, row.Income, row.Rebirths, 2)).toBe(row.Expected)
	end)
end)
