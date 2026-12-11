--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)

type Row = {
	Amount: number,
	Expected: string,
}

describe("InterfaceFormat", function()
	it.each({
		{ Amount = 950, Expected = "$950" },
		{ Amount = 1000, Expected = "$1K" },
		{ Amount = 15240, Expected = "$15.2K" },
		{ Amount = 150000, Expected = "$150K" },
		-- Rounds down, never showing more than the player has.
		{ Amount = 999999, Expected = "$999K" },
		{ Amount = 1000000, Expected = "$1M" },
		{ Amount = 2.5e9, Expected = "$2.5B" },
	} :: { Row })("shows $Amount as $Expected", function(row: Row)
		local text = InterfaceFormat.formatCash(row.Amount)

		expect(text).toBe(row.Expected)
	end)
end)
