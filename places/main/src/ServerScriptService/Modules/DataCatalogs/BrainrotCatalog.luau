--!strict

--[[
	Every brainrot in the game, in Index order, and the mutations each one
	comes in. A brainrot in one mutation is an "entry": player data stores its
	entry key, so never rename a brainrot or mutation live players have.

	Models are in ReplicatedStorage.Brainrots.Models.<Mutation>.<Name>, each
	with its idle in ReplicatedStorage.Brainrots.Idles.<Name>.
]]

const BrainrotPictures = require("./BrainrotPictures")
const BrainrotSheets = require("./BrainrotSheets")

export type Mutation = "Normal" | "Gold" | "Diamond"
export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type Brainrot = { Name: string, Rarity: Rarity }
export type Entry = { Name: string, Rarity: Rarity, Mutation: Mutation }

-- PLACEHOLDERS, until they are decided: cash a customer pays for a brainrot
-- without a mutation. One that a factory floor makes is worth what its floor
-- does; the others go by rarity. See the vault's Config To Ask.
const BASE_WORTH: { [string]: number? } = {
	["Madudung"] = 25,
	["Avocadini Guffo"] = 90,
	["Bananini Kittini"] = 300,
	["Brr Brr Patapim"] = 1_100,
	["Chimpanzini Bananini"] = 3_750,
	["Cappuccino Assassino"] = 13_000,
	["Cocofanto Elefanto"] = 46_000,
	["Bombardiro Crocodilo"] = 160_000,
	["Los Tralaleritos"] = 560_000,
	["Dragon Cannelloni"] = 2_000_000,
}
const RARITY_WORTH: { [string]: number } = {
	Common = 25,
	Uncommon = 300,
	Rare = 3_750,
	Epic = 46_000,
	Legendary = 560_000,
	Mythic = 2_000_000,
}
const MUTATION_WORTH: { [string]: number } = { Normal = 1, Gold = 2, Diamond = 3 }

local Module = {}

Module.Mutations = { "Normal", "Gold", "Diamond" } :: { Mutation }

-- PLACEHOLDER rarities, until they are decided. See the vault's Config To Ask.
Module.Brainrots = {
	{ Name = "Avocadini Guffo", Rarity = "Common" },
	{ Name = "Bambini Crostini", Rarity = "Common" },
	{ Name = "Banana Dancana", Rarity = "Common" },
	{ Name = "Bobrito Bandito", Rarity = "Common" },
	{ Name = "Boneca Ambalabu", Rarity = "Common" },
	{ Name = "Cacto Hipopotamo", Rarity = "Common" },
	{ Name = "Esok Sekolah", Rarity = "Common" },
	{ Name = "Fluri Flura", Rarity = "Common" },
	{ Name = "Lionel Cactuseli", Rarity = "Common" },
	{ Name = "Lirili Larila", Rarity = "Common" },
	{ Name = "Madudung", Rarity = "Common" },
	{ Name = "Agarrini La Pallini", Rarity = "Uncommon" },
	{ Name = "Bananini Kittini", Rarity = "Uncommon" },
	{ Name = "Bananita Dolphinita", Rarity = "Uncommon" },
	{ Name = "Blueberrinni Octopusini", Rarity = "Uncommon" },
	{ Name = "Brr Brr Patapim", Rarity = "Uncommon" },
	{ Name = "Brri Brri Bicus Dicus", Rarity = "Uncommon" },
	{ Name = "Espresso Signora", Rarity = "Uncommon" },
	{ Name = "Ganganzelli Trulala", Rarity = "Uncommon" },
	{ Name = "Gangster Footera", Rarity = "Uncommon" },
	{ Name = "Glorbo Fruttodrillo", Rarity = "Uncommon" },
	{ Name = "Ballerina Cappuccina", Rarity = "Rare" },
	{ Name = "Ballerino Lololo", Rarity = "Rare" },
	{ Name = "Burbaloni Luliloli", Rarity = "Rare" },
	{ Name = "Cappuccino Assassino", Rarity = "Rare" },
	{ Name = "Cavallo Virtuoso", Rarity = "Rare" },
	{ Name = "Chef Crabracadabra", Rarity = "Rare" },
	{ Name = "Chimpanzini Bananini", Rarity = "Rare" },
	{ Name = "Frigo Camelo", Rarity = "Rare" },
	{ Name = "Gorillo Watermelondrillo", Rarity = "Rare" },
	{ Name = "Lerulerulerule", Rarity = "Rare" },
	{ Name = "Bombardiro Crocodilo", Rarity = "Epic" },
	{ Name = "Bombombini Gusini", Rarity = "Epic" },
	{ Name = "Cachorrito Melonito", Rarity = "Epic" },
	{ Name = "Cocofanto Elefanto", Rarity = "Epic" },
	{ Name = "Girafa Celeste", Rarity = "Epic" },
	{ Name = "Illuminato Triangolo", Rarity = "Epic" },
	{ Name = "Job Job Job Sahur", Rarity = "Epic" },
	{ Name = "Matteo", Rarity = "Epic" },
	{ Name = "Chicleteira Bicicleteira", Rarity = "Legendary" },
	{ Name = "Chicleteirina Bicicleteirina", Rarity = "Legendary" },
	{ Name = "Chillin Chili", Rarity = "Legendary" },
	{ Name = "Karkerkar Kurkur", Rarity = "Legendary" },
	{ Name = "La Vacca Saturno Saturnita", Rarity = "Legendary" },
	{ Name = "Los Tralaleritos", Rarity = "Legendary" },
	{ Name = "1x1x1x1", Rarity = "Mythic" },
	{ Name = "Dragon Cannelloni", Rarity = "Mythic" },
	{ Name = "Garamararam", Rarity = "Mythic" },
	{ Name = "La Grande Combinasion", Rarity = "Mythic" },
	{ Name = "Meowl", Rarity = "Mythic" },
} :: { Brainrot }

--[[
	The key player data uses for a brainrot in a mutation.
]]
function Module.entryKey(mutation: Mutation, name: string): string
	return `{mutation}/{name}`
end

const entries: { [string]: Entry? } = {}
for _, mutation in Module.Mutations do
	for _, brainrot in Module.Brainrots do
		entries[Module.entryKey(mutation :: Mutation, brainrot.Name)] = table.freeze({
			Name = brainrot.Name,
			Rarity = brainrot.Rarity,
			Mutation = mutation :: Mutation,
		})
	end
end

function Module.hasEntry(entryKey: string): boolean
	return entries[entryKey] ~= nil
end

--[[
	The brainrot and mutation behind an entry key, or nil for an unknown key.
]]
function Module.getEntry(entryKey: string): Entry?
	return entries[entryKey]
end

--[[
	The cash an entry sells for before any boosts, or nil for an unknown key.
]]
function Module.worth(entryKey: string): number?
	const entry = entries[entryKey]
	if not entry then
		return nil
	end
	const base = BASE_WORTH[entry.Name] or RARITY_WORTH[entry.Rarity]
	return base * MUTATION_WORTH[entry.Mutation]
end

--[[
	The large cut-out picture of a brainrot in a mutation, or "" when it has
	none. Lists use smallPicture, which stays loaded.
]]
function Module.picture(mutation: Mutation, name: string): string
	const id = BrainrotPictures[mutation][name]
	return if id then `rbxassetid://{id}` else ""
end

--[[
	A small picture on a shared sheet: the sheet's image, and where the
	picture sits on it.
]]
function Module.smallPicture(mutation: Mutation, name: string): (string, Vector2, Vector2)
	const index = table.find(BrainrotSheets.Names, name)
	if not index then
		return "", Vector2.zero, Vector2.zero
	end
	const sheet = (index - 1) // BrainrotSheets.CellsPerSheet + 1
	const cell = (index - 1) % BrainrotSheets.CellsPerSheet
	const size = BrainrotSheets.CellSize
	const offset = Vector2.new(cell % BrainrotSheets.Columns, cell // BrainrotSheets.Columns) * size
	return `rbxassetid://{BrainrotSheets.Sheets[mutation][sheet]}`, offset, Vector2.one * size
end

--[[
	Every sheet smallPicture uses.
]]
function Module.sheetImages(): { string }
	const images = {}
	for _, sheets in BrainrotSheets.Sheets do
		for _, id in sheets do
			table.insert(images, `rbxassetid://{id}`)
		end
	end
	return images
end

return Module
