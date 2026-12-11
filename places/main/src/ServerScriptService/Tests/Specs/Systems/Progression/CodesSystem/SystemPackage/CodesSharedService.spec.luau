--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const CodesSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/CodesSystem/SystemPackage/CodesSharedService"
)

type Row = {
	Input: string,
	Expected: string?,
}

describe("CodesSharedService", function()
	it.each({
		{ Input = "release", Expected = "RELEASE" },
		{ Input = "  Release \t", Expected = "RELEASE" },
		{ Input = "   ", Expected = nil },
		{ Input = string.rep("A", 32), Expected = string.rep("A", 32) },
		{ Input = string.rep("A", 33), Expected = nil },
	} :: { Row })("reads '$Input' as $Expected", function(row: Row)
		local code = CodesSharedService.normalize(row.Input)

		expect(code).toBe(row.Expected)
	end)
end)
