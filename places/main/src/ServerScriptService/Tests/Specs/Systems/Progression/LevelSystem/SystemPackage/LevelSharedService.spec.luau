--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const LevelSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LevelSystem/SystemPackage/LevelSharedService"
)

-- Level L needs 10 * L experience.
const RULES: LevelSharedService.Settings = {
	ExperienceBase = 10,
	ExperienceGrowth = 1,
	ExperienceBonusPerRebirth = 0.1,
	RebirthLevel = 12,
	RebirthLevelStep = 6,
}

type Row = {
	Case: string,
	Level: number,
	Experience: number,
	Amount: number,
	Expected: LevelSharedService.Progress,
}

describe("LevelSharedService", function()
	it.each({
		{
			Case = "short of the next level",
			Level = 1,
			Experience = 0,
			Amount = 9,
			Expected = { Level = 1, Experience = 9 },
		},
		{
			Case = "exactly fills a level",
			Level = 1,
			Experience = 5,
			Amount = 5,
			Expected = { Level = 2, Experience = 0 },
		},
		{
			Case = "passes several levels and keeps the rest",
			Level = 1,
			Experience = 0,
			Amount = 35,
			Expected = { Level = 3, Experience = 5 },
		},
	} :: { Row })("adds experience: $Case", function(row: Row)
		const progress = { Level = row.Level, Experience = row.Experience }

		const result = LevelSharedService.addExperience(progress, row.Amount, RULES)

		expect(result).toEqual(row.Expected)
	end)

	it("needs levels 3, 6, 10 and 15 for the first four floors bought", function()
		const levels = {}

		for purchase = 1, 4 do
			table.insert(levels, LevelSharedService.getFloorLevel(purchase))
		end

		expect(levels).toEqual({ 3, 6, 10, 15 })
	end)

	it("needs level 12 for the first rebirth and 6 more for each after", function()
		expect({
			LevelSharedService.getRebirthLevel(0, RULES),
			LevelSharedService.getRebirthLevel(2, RULES),
		}).toEqual({ 12, 24 })
	end)
end)
