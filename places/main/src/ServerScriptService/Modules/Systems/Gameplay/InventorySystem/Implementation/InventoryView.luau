--!strict

--[[
	Which stacks the backpack window lists, and in what order.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const InventorySharedService = require("../SystemPackage/InventorySharedService")

type Stack = InventorySharedService.Stack

-- "Value" joins these once brainrots have an income.
export type Sort = "Rarity" | "Name" | "Newest"
export type Options = {
	Search: string,
	-- The selected filter chips. An empty group lets everything through.
	Rarities: { [string]: boolean },
	Mutations: { [string]: boolean },
	FavoritesOnly: boolean,
	Sort: Sort,
	-- Items on it are left out: they show there instead.
	Hotbar: { string },
}

const RARITY_RANKS: { [string]: number } = {
	Mythic = 1,
	Legendary = 2,
	Epic = 3,
	Rare = 4,
	Uncommon = 5,
	Common = 6,
}
const MUTATION_RANKS: { [string]: number } = {}
for index, mutation in BrainrotCatalog.Mutations do
	MUTATION_RANKS[mutation] = -index
end

local Module = {}

Module.Sorts = { "Rarity", "Name", "Newest" } :: { Sort }

--[[
	The sort after this one, around again at the end.
]]
function Module.nextSort(sort: Sort): Sort
	const index = table.find(Module.Sorts, sort) or 0
	return Module.Sorts[index % #Module.Sorts + 1]
end

function Module.countFilters(
	rarities: { [string]: boolean },
	mutations: { [string]: boolean }
): number
	local count = 0
	for _, group in { rarities, mutations } do
		for _ in group do
			count += 1
		end
	end
	return count
end

--[[
	The keys of the stacks to list, in order: favorites first, then by the
	chosen sort. Equal ones go by name, then best mutation.
]]
function Module.list(
	stacks: { [string]: Stack },
	favorites: { [string]: boolean },
	options: Options
): { string }
	const search = string.lower(options.Search)
	const hasRarities = next(options.Rarities) ~= nil
	const hasMutations = next(options.Mutations) ~= nil

	const keys = {}
	for key in stacks do
		const entry = BrainrotCatalog.getEntry(key)
		if
			entry
			and not table.find(options.Hotbar, key)
			and (not hasRarities or options.Rarities[entry.Rarity])
			and (not hasMutations or options.Mutations[entry.Mutation])
			and (not options.FavoritesOnly or favorites[key])
			and string.find(string.lower(entry.Name), search, 1, true)
		then
			table.insert(keys, key)
		end
	end

	table.sort(keys, function(first: string, second: string): boolean
		const isFirstFavorite = favorites[first] == true
		if isFirstFavorite ~= (favorites[second] == true) then
			return isFirstFavorite
		end
		const a = BrainrotCatalog.getEntry(first) :: BrainrotCatalog.Entry
		const b = BrainrotCatalog.getEntry(second) :: BrainrotCatalog.Entry
		if options.Sort == "Rarity" and a.Rarity ~= b.Rarity then
			return RARITY_RANKS[a.Rarity] < RARITY_RANKS[b.Rarity]
		end
		if options.Sort == "Newest" and stacks[first].ObtainedAt ~= stacks[second].ObtainedAt then
			return stacks[first].ObtainedAt > stacks[second].ObtainedAt
		end
		if a.Name ~= b.Name then
			return a.Name < b.Name
		end
		return MUTATION_RANKS[a.Mutation] < MUTATION_RANKS[b.Mutation]
	end)
	return keys
end

return Module
