--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const InventorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventorySharedService"
)

describe("InventorySharedService", function()
	it("moves an item that is already on the hotbar instead of copying it", function()
		local hotbar = InventorySharedService.withSlot({ "A", "B", "", "", "", "" }, 2, "A")

		expect(hotbar).toEqual({ "", "A", "", "", "", "" })
	end)

	it("swaps a filled slot with an empty one", function()
		local hotbar = InventorySharedService.withSwap({ "A", "B", "", "", "", "" }, 1, 6)

		expect(hotbar).toEqual({ "", "B", "", "", "", "A" })
	end)

	it("gives a player with no saved inventory an empty one", function()
		expect(InventorySharedService.normalize(nil)).toEqual({
			Stacks = {},
			Hotbar = { "", "", "", "", "", "" },
			Favorites = {},
		})
	end)

	it("repairs a saved inventory, keeping what is sound", function()
		local inventory = InventorySharedService.normalize({
			Stacks = {
				Good = { Count = 3, ObtainedAt = 100 },
				NoTime = { Count = 1 },
				Empty = { Count = 0, ObtainedAt = 100 },
				Half = { Count = 1.5, ObtainedAt = 100 },
				Broken = "three",
			},
			-- Not owned, twice, too many slots.
			Hotbar = { "Gone", "Good", "Good", "NoTime", "", "", "Good" },
			Favorites = { Good = true, NoTime = false },
		})

		expect(inventory).toEqual({
			Stacks = {
				Good = { Count = 3, ObtainedAt = 100 },
				NoTime = { Count = 1, ObtainedAt = 0 },
			},
			Hotbar = { "", "Good", "", "NoTime", "", "" },
			Favorites = { Good = true },
		})
	end)
end)
