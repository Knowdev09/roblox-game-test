--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const FakeData = require("@game/ServerScriptService/Tests/Specs/Fakes/FakeData")

local data: any = nil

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
-- Requests in one test come in the same moment; the cooldown is RateLimit's.
jest.mock("@game/ServerScriptService/Modules/Utilities/RateLimit", function()
	return {
		allow = function()
			return true
		end,
	}
end)

const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
) :: any
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)

ManagerSharedService:Configure({
	{
		Key = "Fast",
		Name = "Fast",
		ModelId = 0,
		Rarity = "Common",
		Boosts = { Speed = 0.5 },
		Weight = 1,
	},
})

const PLAYER = {} :: any
local openFloors = 3
ManagerServerService:SetFloorProvider(function()
	return openFloors
end)

describe("ManagerServerService", function()
	beforeEach(function()
		openFloors = 3
		data = FakeData.new({ Managers = { Owned = { Fast = 1 }, Assigned = {} } })
	end)

	it("boosts only the floor the manager is on, and only what it boosts", function()
		expect(ManagerServerService:RequestAssign(PLAYER, 3, "Fast")).toBe(true)

		expect(ManagerServerService:GetMultiplier(PLAYER, 3, "Speed")).toBe(1.5)
		expect(ManagerServerService:GetMultiplier(PLAYER, 3, "Value")).toBe(1)
		expect(ManagerServerService:GetMultiplier(PLAYER, 2, "Speed")).toBe(1)
	end)

	it("stops boosting a floor that is locked again", function()
		ManagerServerService:RequestAssign(PLAYER, 3, "Fast")

		openFloors = 2

		expect(ManagerServerService:GetMultiplier(PLAYER, 3, "Speed")).toBe(1)
	end)

	it("refuses bad floors and managers and changes nothing", function()
		const accepted = {}
		for case, request in
			{
				["locked floor"] = { 4, "Fast" },
				["the headquarters"] = { 1, "Fast" },
				["half a floor"] = { 2.5, "Fast" },
				["not a number"] = { 0 / 0, "Fast" },
				["floor as text"] = { "2", "Fast" },
				["unknown manager"] = { 2, "Nobody" },
				["manager that is not text"] = { 2, {} },
			} :: { [string]: { any } }
		do
			if ManagerServerService:RequestAssign(PLAYER, request[1], request[2]) ~= false then
				table.insert(accepted, case)
			end
		end

		expect(accepted).toEqual({})
		expect(data.Managers.Assigned()).toEqual({})
	end)

	it("keeps every manager when a rebirth frees them", function()
		ManagerServerService:RequestAssign(PLAYER, 2, "Fast")

		ManagerServerService:ReleaseAll(PLAYER)

		expect(data.Managers()).toEqual({ Owned = { Fast = 1 }, Assigned = {} })
	end)

	it("gives one manager for each pack", function()
		expect(ManagerServerService:OpenPacks(PLAYER, 5)).toBe(true)

		expect(data.Managers.Owned()).toEqual({ Fast = 6 })
	end)

	it("opens no pack while the player's data is loading", function()
		data = nil

		expect(ManagerServerService:OpenPacks(PLAYER, 1)).toBe(false)
	end)
end)
