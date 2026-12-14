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

const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
) :: any

InventoryServerService:SetItemCheck(function(key: string)
	return key == "Apple" or key == "Pear"
end)

const PLAYER = {} :: any

describe("InventoryServerService", function()
	beforeEach(function()
		data = FakeData.new({
			Inventory = {
				Stacks = { Apple = { Count = 2, ObtainedAt = 100 } },
				Hotbar = { "Apple", "", "", "", "", "" },
				Favorites = {},
			},
		})
	end)

	it("adds to the stack the player has, keeping when they got it", function()
		expect(InventoryServerService:Add(PLAYER, "Apple", 3)).toBe(true)

		expect(data.Inventory.Stacks.Apple()).toEqual({ Count = 5, ObtainedAt = 100 })
	end)

	it("adds nothing for an unknown item", function()
		expect(InventoryServerService:Add(PLAYER, "Rock", 1)).toBe(false)

		expect(data.Inventory.Stacks.Rock()).toBeNil()
	end)

	it("takes the last one off the hotbar too", function()
		expect(InventoryServerService:Remove(PLAYER, "Apple", 2)).toBe(true)

		expect(data.Inventory.Stacks()).toEqual({})
		expect(data.Inventory.Hotbar()).toEqual({ "", "", "", "", "", "" })
	end)

	it("takes nothing when the player has fewer", function()
		expect(InventoryServerService:Remove(PLAYER, "Apple", 3)).toBe(false)

		expect(InventoryServerService:GetCount(PLAYER, "Apple")).toBe(2)
	end)

	it("refuses bad requests and changes nothing", function()
		const before = data.Inventory()
		const bad: { [string]: { any } } = {
			["slot of an item they lack"] = { "RequestSetSlot", 2, "Pear" },
			["slot above the hotbar"] = { "RequestSetSlot", 7, "Apple" },
			["slot between two"] = { "RequestSetSlot", 1.5, "Apple" },
			["slot that is not a number"] = { "RequestSetSlot", 0 / 0, "Apple" },
			["item that is not text"] = { "RequestSetSlot", 2, {} },
			["swap with no slot"] = { "RequestSwapSlots", 1, "2" },
			["clear below the hotbar"] = { "RequestClearSlot", 0 },
			["favorite of an item they lack"] = { "RequestFavorite", "Pear", true },
			["favorite that is not yes or no"] = { "RequestFavorite", "Apple", 1 },
			["hold that is not text"] = { "RequestHold", 5 },
		}
		const accepted = {}
		for case, request in bad do
			const method = InventoryServerService[request[1]]
			if method(InventoryServerService, PLAYER, request[2], request[3]) ~= false then
				table.insert(accepted, case)
			end
		end

		expect(accepted).toEqual({})
		expect(data.Inventory()).toEqual(before)
	end)

	it("refuses every request while the player's data is loading", function()
		data = nil
		const accepted = {}
		for method, arguments in
			{
				RequestHold = { "Apple" },
				RequestPutAway = {},
				RequestSetSlot = { 2, "Apple" },
				RequestSwapSlots = { 1, 2 },
				RequestClearSlot = { 1 },
				RequestFavorite = { "Apple", true },
			} :: { [string]: { any } }
		do
			if
				InventoryServerService[method](
					InventoryServerService,
					PLAYER,
					table.unpack(arguments)
				) ~= false
			then
				table.insert(accepted, method)
			end
		end

		expect(accepted).toEqual({})
	end)
end)
