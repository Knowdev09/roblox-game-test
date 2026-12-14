--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const FakeData = require("@game/ServerScriptService/Tests/Specs/Fakes/FakeData")

const data = FakeData.new({ Rebirths = 0 })

jest.mock(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService",
	function()
		return {
			GetData = function(_self: any, _player: Player)
				return data
			end,
		}
	end
)
jest.mock("@game/ServerScriptService/Modules/Utilities/RateLimit", function()
	return {
		allow = function()
			return true
		end,
	}
end)

const RebirthServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthServerService"
) :: any

describe("RebirthServerService", function()
	it("takes no part of the price until every requirement is met", function()
		local hasBrainrot = false
		const taken = {}
		RebirthServerService:RegisterRequirement("Cash", function()
			return true
		end)
		RebirthServerService:RegisterRequirement("Brainrots", function()
			return hasBrainrot
		end)
		for _, name in { "Cash", "Brainrots" } do
			RebirthServerService:RegisterPayment(name, function()
				table.insert(taken, name)
			end)
		end

		expect(RebirthServerService:RequestRebirth({})).toBe(false)
		expect(taken).toEqual({})
		expect(data.Rebirths()).toBe(0)

		hasBrainrot = true
		expect(RebirthServerService:RequestRebirth({})).toBe(true)
		expect(#taken).toBe(2)
		expect(data.Rebirths()).toBe(1)
	end)
end)
