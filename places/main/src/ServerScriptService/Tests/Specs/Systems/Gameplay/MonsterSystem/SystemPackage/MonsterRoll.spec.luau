--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const MonsterRoll = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MonsterSystem/SystemPackage/MonsterRoll"
)

describe("MonsterRoll.pick", function()
	it("lands each roll in its weight's band and skips zero weights", function()
		const threeToOne = {
			{ Key = "Common", Weight = 3 },
			{ Key = "Rare", Weight = 1 },
		}
		const zeroFirst = {
			{ Key = "Secret", Weight = 0 },
			{ Key = "Common", Weight = 1 },
		}
		const cases = {
			{ Entries = threeToOne, Roll = 0, Expected = "Common" },
			{ Entries = threeToOne, Roll = 0.74, Expected = "Common" },
			{ Entries = threeToOne, Roll = 0.75, Expected = "Rare" },
			{ Entries = threeToOne, Roll = 0.9999, Expected = "Rare" },
			{ Entries = zeroFirst, Roll = 0, Expected = "Common" },
		}

		const wrong = {}
		for _, case in cases do
			const picked = MonsterRoll.pick(case.Entries, case.Roll)
			if picked ~= case.Expected then
				table.insert(wrong, `roll {case.Roll} picked {picked}, expected {case.Expected}`)
			end
		end

		expect(wrong).toEqual({})
	end)
end)
