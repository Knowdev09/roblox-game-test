--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const RebirthBrainrots = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/Implementation/RebirthBrainrots"
)

-- The first brainrot of a rarity, so a renamed one cannot break the spec.
local function keyOf(mutation: BrainrotCatalog.Mutation, rarity: string): string
	for _, brainrot in BrainrotCatalog.Brainrots do
		if brainrot.Rarity == rarity then
			return BrainrotCatalog.entryKey(mutation, brainrot.Name)
		end
	end
	error("No brainrot of rarity " .. rarity)
end

const COMMON = keyOf("Gold", "Common")
const EPIC = keyOf("Gold", "Epic")
const STACKS = {
	[COMMON] = { Count = 2 },
	[EPIC] = { Count = 1 },
	[keyOf("Normal", "Common")] = { Count = 9 },
}

describe("RebirthBrainrots", function()
	it("takes the most common ones first", function()
		expect(RebirthBrainrots.pick(STACKS, {}, "Gold", 1)).toEqual({ [COMMON] = 1 })
	end)

	it("takes a favorite only when nothing else is left", function()
		const favorites = { [COMMON] = true }

		expect(RebirthBrainrots.pick(STACKS, favorites, "Gold", 1)).toEqual({ [EPIC] = 1 })
		expect(RebirthBrainrots.pick(STACKS, favorites, "Gold", 2)).toEqual({
			[EPIC] = 1,
			[COMMON] = 1,
		})
	end)

	it("takes nothing when the player has too few of the mutation", function()
		expect(RebirthBrainrots.count(STACKS, "Gold")).toBe(3)
		expect(RebirthBrainrots.pick(STACKS, {}, "Gold", 4)).toBeNil()
	end)
end)
