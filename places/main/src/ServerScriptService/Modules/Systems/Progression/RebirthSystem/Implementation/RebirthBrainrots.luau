--!strict

--[[
	Which brainrots a rebirth takes. The Rebirth window counts with the same
	rule the server pays with.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

export type Stacks = { [string]: { Count: number } }

const RARITY_RANKS: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
}

local Module = {}

--[[
	How many brainrots the player has in a mutation.
]]
function Module.count(stacks: Stacks, mutation: string): number
	local total = 0
	for key, stack in stacks do
		const entry = BrainrotCatalog.getEntry(key)
		if entry and entry.Mutation == mutation then
			total += stack.Count
		end
	end
	return total
end

--[[
	How many to take of each brainrot, by entry key: those the player will
	miss least, so favorites go last and rarer ones later. nil if they have
	too few.
]]
function Module.pick(
	stacks: Stacks,
	favorites: { [string]: boolean },
	mutation: string,
	count: number
): { [string]: number }?
	const keys = {}
	for key in stacks do
		const entry = BrainrotCatalog.getEntry(key)
		if entry and entry.Mutation == mutation then
			table.insert(keys, key)
		end
	end
	local function rank(key: string): number
		const entry = BrainrotCatalog.getEntry(key) :: BrainrotCatalog.Entry
		return RARITY_RANKS[entry.Rarity] + if favorites[key] then 10 else 0
	end
	table.sort(keys, function(first: string, second: string): boolean
		const firstRank = rank(first)
		const secondRank = rank(second)
		return if firstRank == secondRank then first < second else firstRank < secondRank
	end)

	const taken = {}
	local left = count
	for _, key in keys do
		if left <= 0 then
			break
		end
		const amount = math.min(stacks[key].Count, left)
		taken[key] = amount
		left -= amount
	end
	return if left <= 0 then taken else nil
end

return Module
