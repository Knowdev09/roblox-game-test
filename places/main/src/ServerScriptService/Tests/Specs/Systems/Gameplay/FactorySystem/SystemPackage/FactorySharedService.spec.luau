--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const FactorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySharedService"
)

const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

describe("FactorySharedService", function()
	it("gives every floor a brainrot worth more than the floor below's", function()
		const problems = {}
		local last = 0
		for floor = FactorySharedService.FirstFloor, FactorySharedService.MaxFloor do
			const name = FactorySharedService.getBrainrot(floor) or "nothing"
			const worth = BrainrotCatalog.worth(BrainrotCatalog.entryKey("Normal", name)) or 0
			if worth <= last then
				table.insert(problems, `floor {floor}: {name}`)
			end
			last = worth
		end

		expect(problems).toEqual({})
		expect(FactorySharedService.getBrainrot(1)).toBeNil()
	end)

	it("prices only real buttons, on production floors", function()
		expect(FactorySharedService.getStaffPrice(2, "Worker1")).toBe(10)
		expect(FactorySharedService.getStaffPrice(1, "Worker1")).toBeNil()
		expect(FactorySharedService.getStaffPrice(2, "Worker5")).toBeNil()
		expect(FactorySharedService.getStaffPrice(2, "StartButton")).toBeNil()
	end)

	it("sells floors up to the highest", function()
		expect(FactorySharedService.getFloorPrice(FactorySharedService.FirstFloor)).toBeNil()
		expect(FactorySharedService.getFloorPrice(3)).toBe(1000)
		expect(FactorySharedService.getFloorPrice(FactorySharedService.MaxFloor + 1)).toBeNil()
	end)

	it("stops selling an upgrade at its highest level", function()
		const highest = (FactorySharedService.Upgrades :: any).Price.MaxLevel

		expect(FactorySharedService.getUpgradePrice("Price", highest - 1)).never.toBeNil()
		expect(FactorySharedService.getUpgradePrice("Price", highest)).toBeNil()
	end)

	it("makes diamond ones only after a rebirth", function()
		expect(FactorySharedService.getMutation(0, 1, false)).toBe("Gold")
		expect(FactorySharedService.getMutation(0, 1, true)).toBe("Diamond")
		expect(FactorySharedService.getMutation(0.99, 1, true)).toBe("Normal")
	end)

	it("never mutates more than half, however lucky", function()
		expect(FactorySharedService.getMutation(0.51, 1000, true)).toBe("Normal")
	end)
end)
