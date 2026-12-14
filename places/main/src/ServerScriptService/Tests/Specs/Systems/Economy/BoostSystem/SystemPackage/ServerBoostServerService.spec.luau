--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const ServerBoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/ServerBoostServerService"
)

describe("ServerBoostServerService", function()
	it.each({
		{ Case = "starts an ended boost from now", Current = 50, Expected = 130 },
		{ Case = "adds to a running boost", Current = 120, Expected = 150 },
		{ Case = "stops at the longest time allowed", Current = 190, Expected = 200 },
	})("$Case", function(row: any)
		expect(ServerBoostServerService.extend(row.Current, 100, 30, 100)).toBe(row.Expected)
	end)
end)
