--!strict

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Secret"

export type RarityInfo = {
	Weight: number,
	Color: Color3,
}

export type Monster = {
	Id: string,
	Name: string,
	Rarity: Rarity,
	-- Coins per second while caged.
	Income: number,
}

local Module = {}

Module.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Secret" } :: { string }

Module.Rarities = {
	Common = { Weight = 60, Color = Color3.fromRGB(190, 190, 190) },
	Uncommon = { Weight = 25, Color = Color3.fromRGB(90, 200, 90) },
	Rare = { Weight = 10, Color = Color3.fromRGB(70, 140, 255) },
	Epic = { Weight = 4, Color = Color3.fromRGB(170, 80, 255) },
	Legendary = { Weight = 0.9, Color = Color3.fromRGB(255, 190, 40) },
	Secret = { Weight = 0.1, Color = Color3.fromRGB(255, 50, 80) },
} :: { [string]: RarityInfo }

-- Selling returns this many seconds of the monster's income.
Module.SELL_SECONDS = 10

local monsterList: { Monster } = {
	{ Id = "Blorp", Name = "Blorp", Rarity = "Common", Income = 1 },
	{ Id = "Snizzle", Name = "Snizzle", Rarity = "Common", Income = 1 },
	{ Id = "Mossmaw", Name = "Mossmaw", Rarity = "Uncommon", Income = 3 },
	{ Id = "Fizzwick", Name = "Fizzwick", Rarity = "Uncommon", Income = 3 },
	{ Id = "Glimmerfang", Name = "Glimmerfang", Rarity = "Rare", Income = 10 },
	{ Id = "Thornback", Name = "Thornback", Rarity = "Rare", Income = 10 },
	{ Id = "Voidlet", Name = "Voidlet", Rarity = "Epic", Income = 35 },
	{ Id = "Emberhorn", Name = "Emberhorn", Rarity = "Epic", Income = 35 },
	{ Id = "Starwyrm", Name = "Starwyrm", Rarity = "Legendary", Income = 150 },
	{ Id = "TheUnnamed", Name = "The Unnamed", Rarity = "Secret", Income = 1000 },
}

Module.Monsters = {} :: { [string]: Monster? }
Module.ByRarity = {} :: { [string]: { Monster } }
for _, monster in monsterList do
	Module.Monsters[monster.Id] = monster
	local group = Module.ByRarity[monster.Rarity] or {}
	table.insert(group, monster)
	Module.ByRarity[monster.Rarity] = group
end

return Module
