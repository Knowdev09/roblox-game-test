--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const MarketplaceSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceSharedService"
)

type Row = {
	Input: string,
	Expected: string?,
}

describe("MarketplaceSharedService", function()
	it.each({
		{ Input = "builder_man9", Expected = "builder_man9" },
		{ Input = "  @Builderman ", Expected = "Builderman" },
		{ Input = string.rep("a", 20), Expected = string.rep("a", 20) },
		{ Input = string.rep("a", 21), Expected = nil },
		{ Input = "two words", Expected = nil },
		{ Input = " ", Expected = nil },
	} :: { Row })("reads the typed username '$Input' as $Expected", function(row: Row)
		local username = MarketplaceSharedService.normalizeUsername(row.Input)

		expect(username).toBe(row.Expected)
	end)
end)
