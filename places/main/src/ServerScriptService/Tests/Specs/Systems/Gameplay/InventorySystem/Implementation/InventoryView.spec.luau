--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const InventoryView = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/Implementation/InventoryView"
)

-- The first brainrot of a rarity, so a renamed one cannot break the spec.
local function nameOf(rarity: string): string
	for _, brainrot in BrainrotCatalog.Brainrots do
		if brainrot.Rarity == rarity then
			return brainrot.Name
		end
	end
	error("No brainrot of rarity " .. rarity)
end

const COMMON = nameOf("Common")
const MYTHIC = nameOf("Mythic")
const STACKS = {
	[`Normal/{COMMON}`] = { Count = 5, ObtainedAt = 300 },
	[`Gold/{COMMON}`] = { Count = 1, ObtainedAt = 100 },
	[`Normal/{MYTHIC}`] = { Count = 1, ObtainedAt = 200 },
}

type Row = {
	Case: string,
	Options: { [string]: any },
	Favorites: { [string]: boolean }?,
	Expected: { string },
}

describe("InventoryView", function()
	it.each({
		{
			Case = "by rarity, then best mutation",
			Options = {},
			Expected = { `Normal/{MYTHIC}`, `Gold/{COMMON}`, `Normal/{COMMON}` },
		},
		{
			Case = "newest first",
			Options = { Sort = "Newest" },
			Expected = { `Normal/{COMMON}`, `Normal/{MYTHIC}`, `Gold/{COMMON}` },
		},
		{
			Case = "favorites before any sort",
			Options = {},
			Favorites = { [`Normal/{COMMON}`] = true },
			Expected = { `Normal/{COMMON}`, `Normal/{MYTHIC}`, `Gold/{COMMON}` },
		},
		{
			Case = "only favorites when asked",
			Options = { FavoritesOnly = true },
			Favorites = { [`Gold/{COMMON}`] = true },
			Expected = { `Gold/{COMMON}` },
		},
		{
			Case = "names that match the search, in any case",
			Options = { Search = string.upper(MYTHIC) },
			Expected = { `Normal/{MYTHIC}` },
		},
		{
			Case = "what passes both filter groups",
			Options = { Rarities = { Common = true }, Mutations = { Gold = true } },
			Expected = { `Gold/{COMMON}` },
		},
		{
			Case = "nothing that is on the hotbar",
			Options = { Hotbar = { `Normal/{MYTHIC}`, "", "", "", "", "" } },
			Expected = { `Gold/{COMMON}`, `Normal/{COMMON}` },
		},
	} :: { Row })("lists $Case", function(row: Row)
		local options: any = {
			Search = "",
			Rarities = {},
			Mutations = {},
			FavoritesOnly = false,
			Sort = "Rarity",
			Hotbar = {},
		}
		for key, value in row.Options do
			options[key] = value
		end

		local keys = InventoryView.list(STACKS, row.Favorites or {}, options)

		expect(keys).toEqual(row.Expected)
	end)
end)
