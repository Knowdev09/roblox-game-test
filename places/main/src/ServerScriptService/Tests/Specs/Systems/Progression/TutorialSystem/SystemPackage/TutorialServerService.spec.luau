--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const FakeData = require("@game/ServerScriptService/Tests/Specs/Fakes/FakeData")

const PLAYER = { UserId = 1 } :: any

local data: any = nil

jest.mock(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService",
	function()
		return {
			GetData = function()
				return data
			end,
		}
	end
)

const TutorialServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/SystemPackage/TutorialServerService"
)

describe("TutorialServerService", function()
	it("finishes the steps done in a row and stops at the first that isn't", function()
		data = FakeData.new({ TutorialStep = 1 })
		const done = { true, true, true, false, true }
		TutorialServerService:SetCheck(#done, function(_player, step)
			return done[step]
		end)

		TutorialServerService:Refresh(PLAYER)

		expect(data.TutorialStep()).toBe(3)
	end)

	it("stays at the last step once the tutorial is over", function()
		data = FakeData.new({ TutorialStep = 0 })
		TutorialServerService:SetCheck(2, function()
			return true
		end)

		TutorialServerService:Refresh(PLAYER)
		TutorialServerService:Refresh(PLAYER)

		expect(data.TutorialStep()).toBe(2)
	end)
end)
