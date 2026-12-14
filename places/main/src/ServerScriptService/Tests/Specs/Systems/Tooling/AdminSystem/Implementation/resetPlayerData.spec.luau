--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const DataTemplate =
	require("@game/ServerScriptService/Modules/Systems/Core/DataSystem/Implementation/DataTemplate")
const resetPlayerData = require(
	"@game/ServerScriptService/Modules/Systems/Tooling/AdminSystem/Implementation/resetPlayerData"
)

describe("resetPlayerData", function()
	it("wipes progress but nothing that was paid for", function()
		const current: any = table.clone(DataTemplate)
		current.Coins = 500
		current.Rebirths = 3
		current.Receipts = { "purchase" }
		current.GiftedPasses = { VIP = true }
		current.Potions = { Cash = 2 }
		current.Managers = { Owned = { Fast = 2 }, Assigned = { ["1"] = "Fast" } }

		const fresh = resetPlayerData(current, DataTemplate)

		expect(fresh.Coins).toBe(DataTemplate.Coins)
		expect(fresh.Rebirths).toBe(0)
		expect(fresh.Receipts).toEqual({ "purchase" })
		expect(fresh.GiftedPasses).toEqual({ VIP = true })
		expect(fresh.Potions).toEqual({ Cash = 2 })
		expect(fresh.Managers).toEqual({ Owned = { Fast = 2 }, Assigned = {} })
	end)
end)
