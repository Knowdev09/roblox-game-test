--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const FakeData = require("@game/ServerScriptService/Tests/Specs/Fakes/FakeData")

local data: any = nil
local isNear = true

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
-- The factory needs a running game.
jest.mock(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService",
	function()
		return {
			IsNearSpot = function()
				return isNear
			end,
		}
	end
)

const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
) :: any
const MachineServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MachineSystem/SystemPackage/MachineServerService"
) :: any
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
) :: any

const PLAYER = {} :: any
local prizes = 0
InventoryServerService:SetItemCheck(function()
	return true
end)
for _, kind in { "Cash", "Boost" } do
	RewardServerService:RegisterGranter(kind, function()
		prizes += 1
		return true
	end)
end

describe("MachineServerService", function()
	beforeEach(function()
		isNear = true
		prizes = 0
		data = FakeData.new({
			Coins = 0,
			TotalEarned = 0,
			Rebirths = 0,
			LastSpin = 0,
			Index = { Discovered = {} },
			Inventory = { Stacks = {}, Hotbar = { "" }, Favorites = {} },
		})
	end)

	it("sells a capsule only to a player who can pay", function()
		data.Coins(MachineServerService.CapsulePrice - 1)
		expect(MachineServerService:RequestOpenCapsule(PLAYER)).never.toBeNil()
		expect(next(data.Inventory.Stacks())).toBeNil()

		data.Coins(MachineServerService.CapsulePrice)
		const _, key = MachineServerService:RequestOpenCapsule(PLAYER)

		expect(data.Coins()).toBe(0)
		expect(data.Inventory.Stacks()[key].Count).toBe(1)
	end)

	it("spins for free once per cooldown", function()
		const _, index = MachineServerService:RequestSpin(PLAYER)
		const problem = MachineServerService:RequestSpin(PLAYER)

		expect(index).never.toBeNil()
		expect(problem).never.toBeNil()
		expect(prizes).toBe(1)
	end)

	it("does nothing for a player who is far away", function()
		isNear = false
		data.Coins(MachineServerService.CapsulePrice)

		MachineServerService:RequestSpin(PLAYER)
		MachineServerService:RequestOpenCapsule(PLAYER)

		expect(prizes).toBe(0)
		expect(data.Coins()).toBe(MachineServerService.CapsulePrice)
	end)

	it("refuses to mutate what the player doesn't hold", function()
		data.Coins(1e9)

		for _, key in { "Normal/Madudung", 5, "" } :: { any } do
			expect(MachineServerService:RequestMutate(PLAYER, key)).never.toBeNil()
		end

		expect(data.Coins()).toBe(1e9)
	end)
end)
