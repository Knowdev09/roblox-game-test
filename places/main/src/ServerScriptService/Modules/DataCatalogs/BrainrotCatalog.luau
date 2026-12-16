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
-- without a mutation: its floor's worth times its place in the floor's pool
-- (1, 2, 4, 10, 30). Brainrots in no pool go by rarity. See the vault's
-- Config To Ask.
const BASE_WORTH: { [string]: number? } = {
	["Madudung"] = 25,
	["Bambini Crostini"] = 50,
	["Avocadini Guffo"] = 90,
	["Banana Dancana"] = 100,
	["Cacto Hipopotamo"] = 180,
	["Bobrito Bandito"] = 250,
	["Bananini Kittini"] = 300,
	["Esok Sekolah"] = 360,
	["Lirili Larila"] = 600,
	["Boneca Ambalabu"] = 750,
	["Fluri Flura"] = 900,
	["Brr Brr Patapim"] = 1_100,
	["Agarrini La Pallini"] = 1_200,
	["Brri Brri Bicus Dicus"] = 2_200,
	["Lionel Cactuseli"] = 2_700,
	["Bananita Dolphinita"] = 3_000,
	["Chimpanzini Bananini"] = 3_750,
	["Espresso Signora"] = 4_400,
	["Glorbo Fruttodrillo"] = 7_500,
	["Blueberrinni Octopusini"] = 9_000,
	["Ganganzelli Trulala"] = 11_000,
	["Cappuccino Assassino"] = 13_000,
	["Ballerina Cappuccina"] = 15_000,
	["Cavallo Virtuoso"] = 26_000,
	["Gangster Footera"] = 33_000,
	["Ballerino Lololo"] = 37_500,
	["Cocofanto Elefanto"] = 46_000,
	["Chef Crabracadabra"] = 52_000,
	["Lerulerulerule"] = 92_000,
	["Burbaloni Luliloli"] = 112_500,
	["Frigo Camelo"] = 130_000,
	["Bombardiro Crocodilo"] = 160_000,
	["Bombombini Gusini"] = 184_000,
	["Illuminato Triangolo"] = 320_000,
	["Gorillo Watermelondrillo"] = 390_000,
	["Cachorrito Melonito"] = 460_000,
	["Los Tralaleritos"] = 560_000,
	["Job Job Job Sahur"] = 640_000,
	["Chicleteirina Bicicleteirina"] = 1_120_000,
	["Girafa Celeste"] = 1_380_000,
	["Matteo"] = 1_600_000,
	["Dragon Cannelloni"] = 2_000_000,
	["Chillin Chili"] = 2_240_000,
	["1x1x1x1"] = 4_000_000,
	["Chicleteira Bicicleteira"] = 4_800_000,
	["Karkerkar Kurkur"] = 5_600_000,
	["Garamararam"] = 8_000_000,
	["La Vacca Saturno Saturnita"] = 16_800_000,
	["La Grande Combinasion"] = 20_000_000,
	["Meowl"] = 60_000_000,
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
-- A rarity is a brainrot's place in its floor's pool, so it says how often
-- it comes out: keep both in step with FactorySharedService.FloorPools.
Module.Brainrots = {
	{ Name = "Avocadini Guffo", Rarity = "Common" },
	{ Name = "Bananini Kittini", Rarity = "Common" },
	{ Name = "Bombardiro Crocodilo", Rarity = "Common" },
	{ Name = "Brr Brr Patapim", Rarity = "Common" },
	{ Name = "Cappuccino Assassino", Rarity = "Common" },
	{ Name = "Chimpanzini Bananini", Rarity = "Common" },
	{ Name = "Cocofanto Elefanto", Rarity = "Common" },
	{ Name = "Dragon Cannelloni", Rarity = "Common" },
	{ Name = "Los Tralaleritos", Rarity = "Common" },
	{ Name = "Madudung", Rarity = "Common" },
	{ Name = "1x1x1x1", Rarity = "Uncommon" },
	{ Name = "Bambini Crostini", Rarity = "Uncommon" },
	{ Name = "Brri Brri Bicus Dicus", Rarity = "Uncommon" },
	{ Name = "Cacto Hipopotamo", Rarity = "Uncommon" },
	{ Name = "Cavallo Virtuoso", Rarity = "Uncommon" },
	{ Name = "Chicleteirina Bicicleteirina", Rarity = "Uncommon" },
	{ Name = "Glorbo Fruttodrillo", Rarity = "Uncommon" },
	{ Name = "Illuminato Triangolo", Rarity = "Uncommon" },
	{ Name = "Lerulerulerule", Rarity = "Uncommon" },
	{ Name = "Lirili Larila", Rarity = "Uncommon" },
	{ Name = "Agarrini La Pallini", Rarity = "Rare" },
	{ Name = "Ballerina Cappuccina", Rarity = "Rare" },
	{ Name = "Banana Dancana", Rarity = "Rare" },
	{ Name = "Bombombini Gusini", Rarity = "Rare" },
	{ Name = "Chef Crabracadabra", Rarity = "Rare" },
	{ Name = "Chillin Chili", Rarity = "Rare" },
	{ Name = "Esok Sekolah", Rarity = "Rare" },
	{ Name = "Espresso Signora", Rarity = "Rare" },
	{ Name = "Garamararam", Rarity = "Rare" },
	{ Name = "Job Job Job Sahur", Rarity = "Rare" },
	{ Name = "Ballerino Lololo", Rarity = "Epic" },
	{ Name = "Bananita Dolphinita", Rarity = "Epic" },
	{ Name = "Bobrito Bandito", Rarity = "Epic" },
	{ Name = "Cachorrito Melonito", Rarity = "Epic" },
	{ Name = "Fluri Flura", Rarity = "Epic" },
	{ Name = "Frigo Camelo", Rarity = "Epic" },
	{ Name = "Ganganzelli Trulala", Rarity = "Epic" },
	{ Name = "Karkerkar Kurkur", Rarity = "Epic" },
	{ Name = "La Grande Combinasion", Rarity = "Epic" },
	{ Name = "Matteo", Rarity = "Epic" },
	{ Name = "Blueberrinni Octopusini", Rarity = "Legendary" },
	{ Name = "Boneca Ambalabu", Rarity = "Legendary" },
	{ Name = "Burbaloni Luliloli", Rarity = "Legendary" },
	{ Name = "Gangster Footera", Rarity = "Legendary" },
	{ Name = "Lionel Cactuseli", Rarity = "Legendary" },
	{ Name = "Chicleteira Bicicleteira", Rarity = "Mythic" },
	{ Name = "Girafa Celeste", Rarity = "Mythic" },
	{ Name = "Gorillo Watermelondrillo", Rarity = "Mythic" },
	{ Name = "La Vacca Saturno Saturnita", Rarity = "Mythic" },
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
