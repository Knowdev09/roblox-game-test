--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const FakeData = require("@game/ServerScriptService/Tests/Specs/Fakes/FakeData")

const THIEF = { UserId = 1 } :: any
const OWNER = { UserId = 2 } :: any
const PLOT = 4
const ITEM = 7

local datas: { [any]: any } = {}
local items: { [number]: any } = {}
local isNear = true

jest.mock(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService",
	function()
		return {
			GetData = function(_self: any, player: Player)
				return datas[player]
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
-- The plots and factories need a running game.
jest.mock(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotServerService",
	function()
		return {
			GetOwner = function(_self: any, plotId: number)
				return if plotId == PLOT then OWNER else nil
			end,
		}
	end
)
jest.mock(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService",
	function()
		return {
			FindItem = function(_self: any, plotId: number, itemId: number)
				return if plotId == PLOT then items[itemId] else nil
			end,
			RemoveItem = function(_self: any, _plotId: number, itemId: number)
				const isThere = items[itemId] ~= nil
				items[itemId] = nil
				return isThere
			end,
			IsNearItem = function()
				return isNear
			end,
		}
	end
)

const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
) :: any
const StealServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/StealSystem/SystemPackage/StealServerService"
) :: any

const KEY = "Gold/Madudung"
InventoryServerService:SetItemCheck(function()
	return true
end)

local function newData(rebirths: number): any
	return FakeData.new({
		Rebirths = rebirths,
		Factory = { Floors = 2 },
		PendingSteals = {},
		Inventory = { Stacks = {}, Hotbar = { "" }, Favorites = {} },
	})
end

local function countOf(key: string): number
	return InventoryServerService:GetCount(THIEF, key)
end

describe("StealServerService", function()
	beforeEach(function()
		isNear = true
		items = { [ITEM] = { Id = ITEM, Key = KEY } }
		datas = { [THIEF] = newData(0), [OWNER] = newData(0) }
	end)

	it("moves the brainrot to the thief once the purchase is done", function()
		const problem, product = StealServerService:RequestSteal(THIEF, PLOT, ITEM)
		expect(problem).toBeNil()
		expect(items[ITEM]).never.toBeNil()

		expect(StealServerService:Grant(THIEF, product)).toBe(true)

		expect(items[ITEM]).toBeNil()
		expect(countOf(KEY)).toBe(1)
	end)

	it("gives the same kind when the brainrot was sold during the purchase", function()
		const _, product = StealServerService:RequestSteal(THIEF, PLOT, ITEM)
		items[ITEM] = nil

		expect(StealServerService:Grant(THIEF, product)).toBe(true)

		expect(countOf(KEY)).toBe(1)
	end)

	it("gives nothing for a product the player never asked for", function()
		expect(StealServerService:Grant(THIEF, "Steal1")).toBe(false)
	end)

	it("refuses owners too many rebirths above, further with the pass", function()
		datas[OWNER] = newData(2)
		expect(StealServerService:RequestSteal(THIEF, PLOT, ITEM)).toBe("Rebirth too low")

		StealServerService:SetPassCheck(function()
			return true
		end)
		const problem = StealServerService:RequestSteal(THIEF, PLOT, ITEM)
		StealServerService:SetPassCheck(function()
			return false
		end)

		expect(problem).toBeNil()
	end)

	it("refuses a brainrot that isn't there", function()
		const requests: { { any } } = {
			{ "4", ITEM },
			{ PLOT, 0 / 0 },
			{ PLOT, 99 },
			{ 1, ITEM },
		}
		for _, request in requests do
			const problem, product = StealServerService:RequestSteal(THIEF, request[1], request[2])

			expect(problem).never.toBeNil()
			expect(product).toBeNil()
		end
	end)

	it("costs more the further above the thief the brainrot is", function()
		const getProduct = StealServerService.getProduct

		expect(getProduct(25, 25)).toBe("Steal1")
		expect(getProduct(26, 25)).toBe("Steal2")
		expect(getProduct(2_000_000, 25)).toBe("Steal5")
	end)
end)
