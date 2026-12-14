--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const MachineSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MachineSystem/SystemPackage/MachineSharedService"
)

const UNLOCKED = MachineSharedService.DiamondRebirths

local function total(chances: { any }): number
	local sum = 0
	for _, entry in chances do
		sum += entry.Chance
	end
	return math.round(sum * 1e6) / 1e6
end

describe("MachineSharedService", function()
	it("shows chances that add up to 100%", function()
		expect(total(MachineSharedService.CapsuleChances)).toBe(1)
		expect(total(MachineSharedService.Prizes)).toBe(1)
	end)

	it("has a brainrot of every rarity a capsule can hold", function()
		local missing = {}
		local roll = 0
		for _, row in MachineSharedService.CapsuleChances do
			for _, brainrotRoll in { 0, 0.999999 } do
				const key = MachineSharedService.rollCapsule(roll + row.Chance / 2, brainrotRoll)
				const entry = BrainrotCatalog.getEntry(key)
				if not entry or entry.Rarity ~= row.Rarity then
					table.insert(missing, row.Rarity)
				end
			end
			roll += row.Chance
		end

		expect(missing).toEqual({})
	end)

	it("only mutates upward, and to diamond after its rebirth", function()
		const roll = MachineSharedService.rollMutation

		expect(roll("Normal/Madudung", 0, 0)).toBe("Gold/Madudung")
		expect(roll("Normal/Madudung", UNLOCKED, 0)).toBe("Diamond/Madudung")
		expect(roll("Normal/Madudung", UNLOCKED, 0.999)).toBe("Normal/Madudung")
		expect(roll("Gold/Madudung", 0, 0)).toBe("Gold/Madudung")
		expect(roll("Gold/Madudung", UNLOCKED, 0)).toBe("Diamond/Madudung")
		expect(roll("Diamond/Madudung", UNLOCKED, 0)).toBe("Diamond/Madudung")
	end)

	it("gives the next free spin a full cooldown after the last", function()
		const cooldown = MachineSharedService.SpinCooldownSeconds

		expect(MachineSharedService.getSpinSecondsLeft(0, 1_700_000_000)).toBe(0)
		expect(MachineSharedService.getSpinSecondsLeft(100, 100)).toBe(cooldown)
		expect(MachineSharedService.getSpinSecondsLeft(100, 100 + cooldown)).toBe(0)
	end)
end)
