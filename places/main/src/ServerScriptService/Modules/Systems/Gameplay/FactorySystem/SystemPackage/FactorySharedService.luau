--!strict

--[[
	The factory's rules and numbers: what each floor makes, what everything
	costs and how fast it runs. Floor 1 is the headquarters; floors from
	FirstFloor up make brainrots.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

-- What one reel of a roll lands on.
export type RollTile = "Luck" | "Bonus" | "Brainrot"
-- A roll so far: its luck multiplier (1, then 2 to 128) and the Bonuses
-- landed in a row.
export type RollChain = { Luck: number, Bonuses: number }
-- What the server sends the roller: the tiles landed in order, then the
-- brainrot, with the luck it was rolled at. An ultra roll also sends the two
-- sealed picks the player does not get.
export type RollResult = {
	Floor: number,
	Tiles: { RollTile },
	Key: string,
	Luck: number,
	IsUltra: boolean,
	Missed: { string }?,
}

export type UpgradeKind = "WorkerSpeed" | "WalkSpeed" | "Price" | "ConveyorSpeed"
export type Upgrade = { BaseCost: number, CostGrowth: number, Step: number, MaxLevel: number }

local Module = {}
Module.__index = Module

-- Each luck tile in a roll doubles its luck up to this, and this many Bonuses
-- in a row make the next reel an ultra roll.
Module.MaxRollLuck = 128
Module.UltraBonuses = 4

-- PLACEHOLDERS: every number and brainrot below waits on the vault's Config To
-- Ask. They aim at a second production floor after about 10 minutes.

-- What each production floor can make, lowest first. Every finished brainrot
-- is rolled from its floor's pool, first the most common. The catalog's
-- rarities follow the places in the pool.
Module.FloorPools = {
	{ "Madudung", "Bambini Crostini", "Banana Dancana", "Bobrito Bandito", "Boneca Ambalabu" },
	{ "Avocadini Guffo", "Cacto Hipopotamo", "Esok Sekolah", "Fluri Flura", "Lionel Cactuseli" },
	{
		"Bananini Kittini",
		"Lirili Larila",
		"Agarrini La Pallini",
		"Bananita Dolphinita",
		"Blueberrinni Octopusini",
	},
	{
		"Brr Brr Patapim",
		"Brri Brri Bicus Dicus",
		"Espresso Signora",
		"Ganganzelli Trulala",
		"Gangster Footera",
	},
	{
		"Chimpanzini Bananini",
		"Glorbo Fruttodrillo",
		"Ballerina Cappuccina",
		"Ballerino Lololo",
		"Burbaloni Luliloli",
	},
	{
		"Cappuccino Assassino",
		"Cavallo Virtuoso",
		"Chef Crabracadabra",
		"Frigo Camelo",
		"Gorillo Watermelondrillo",
	},
	{
		"Cocofanto Elefanto",
		"Lerulerulerule",
		"Bombombini Gusini",
		"Cachorrito Melonito",
		"Girafa Celeste",
	},
	{
		"Bombardiro Crocodilo",
		"Illuminato Triangolo",
		"Job Job Job Sahur",
		"Matteo",
		"Chicleteira Bicicleteira",
	},
	{
		"Los Tralaleritos",
		"Chicleteirina Bicicleteirina",
		"Chillin Chili",
		"Karkerkar Kurkur",
		"La Vacca Saturno Saturnita",
	},
	{ "Dragon Cannelloni", "1x1x1x1", "Garamararam", "La Grande Combinasion", "Meowl" },
}
Module.Upgrades = {
	WorkerSpeed = { BaseCost = 150, CostGrowth = 1.9, Step = 0.1, MaxLevel = 20 },
	WalkSpeed = { BaseCost = 150, CostGrowth = 1.9, Step = 0.1, MaxLevel = 20 },
	Price = { BaseCost = 400, CostGrowth = 2.1, Step = 0.1, MaxLevel = 20 },
	ConveyorSpeed = { BaseCost = 250, CostGrowth = 2, Step = 0.15, MaxLevel = 10 },
} :: { [UpgradeKind]: Upgrade }
const WORKER_PRICES = { 10, 20, 30, 40 }
const CARRIER_PRICE = 100
const STAFF_PRICE_GROWTH = 6
const FLOOR_PRICE = 1_000
const FLOOR_PRICE_GROWTH = 6.5
const SLOT_PRICES = { 500, 10_000, 250_000 }
-- What unlocking each podium past the first few costs.
const PODIUM_PRICES = { 5_000, 50_000, 500_000, 5_000_000, 50_000_000 }
-- A brainrot on a podium earns this share of its sale price every second.
const PODIUM_INCOME_SHARE = 0.01
-- Seconds a worker walks and crafts for one part, and a carrier's whole trip.
const WALK_SECONDS = 4.8
const CRAFT_SECONDS = 3.2
const CARRY_SECONDS = 3.2
const PLAYER_CRAFT_SECONDS = 1.5
const BELT_SPEED = 10
-- How often each place in a floor's pool comes out, first the most common.
const POOL_WEIGHTS = { 60, 25, 10, 4, 1 }
-- An ultra roll picks from the last two of the pool, Epic and the best.
const ULTRA_WEIGHTS = { 65, 35 }
-- Chances that a reel lands a luck tile or a Bonus instead of a brainrot. A
-- tile in a row of the same tile is likelier: four Bonuses come about once in
-- 1,300 rolls, and x128 luck once in 80,000.
const LUCK_TILE_CHANCE = 0.05
const LUCK_STREAK_CHANCE = 0.25
const BONUS_TILE_CHANCE = 0.05
const BONUS_STREAK_CHANCE = 0.25
const GOLD_CHANCE = 0.05
const DIAMOND_CHANCE = 0.02
const MAX_MUTATION_CHANCE = 0.5
-- A customer thinks this long before taking a brainrot, longer for a mutated
-- one, so its owner can take it first.
const BROWSE_SECONDS = 5
const MUTATED_BROWSE_SECONDS = 12
-- Customers browse no faster than this share of the usual time.
const MIN_BROWSE_SHARE = 0.3

Module.DeskCount = 4
Module.FirstFloor = 2
Module.MaxFloor = Module.FirstFloor + #Module.FloorPools - 1
Module.SlotsPerUpgrade = 6
-- Podiums open from the start, and in all.
-- Seconds one reel of a roll spins.
Module.RollSeconds = 2.5
Module.StartPodiums = 3
Module.MaxPodiums = Module.StartPodiums + #PODIUM_PRICES
Module.PodiumIncomeShare = PODIUM_INCOME_SHARE
Module.MaxSlots = 24
Module.PlayerCraftSeconds = PLAYER_CRAFT_SECONDS
-- Finished brainrots that fit on a floor's assembly table.
Module.StackLimit = 3
-- Studs between brainrots on the main belt.
Module.BeltSpacing = 5
-- From leaving the display to paying, and from paying to being out of sight.
Module.CheckoutSeconds = 5
Module.LeaveSeconds = 6
-- The player's attribute for what they carry from a desk to the next step:
-- "Part", a brainrot's entry key, or nil.
Module.CarryAttribute = "FactoryCarry"
Module.CarriedPart = "Part"
-- In ReplicatedStorage: a folder per plot with the state clients draw.
Module.StateFolderName = "Factories"

--[[
	The brainrots a floor can make, the most common first, or nil for a floor
	that makes none.
]]
function Module.getPool(floor: number): { string }?
	return Module.FloorPools[floor - Module.FirstFloor + 1]
end

--[[
	The brainrot a floor makes most often, or nil for a floor that makes none.
]]
function Module.getBrainrot(floor: number): string?
	const pool = Module.getPool(floor)
	return if pool then pool[1] else nil
end

--[[
	The chance of each place in a floor's pool. Luck multiplies the weight of
	every place but the most common one.
]]
function Module.getPoolChances(luck: number): { number }
	local total = 0
	const weights = {}
	for index, weight in POOL_WEIGHTS do
		weights[index] = if index == 1 then weight else weight * luck
		total += weights[index]
	end
	for index, weight in weights do
		weights[index] = weight / total
	end
	return weights
end

--[[
	The brainrot a floor makes for a roll from 0 to 1, or nil for a floor that
	makes none.
]]
--[[
	What the next reel of a roll lands on, for a roll from 0 to 1. A chain at
	full luck lands no more luck tiles.
]]
function Module.getRollTile(chain: RollChain, roll: number): RollTile
	const luckChance = if chain.Luck >= Module.MaxRollLuck
		then 0
		elseif chain.Luck > 1 then LUCK_STREAK_CHANCE
		else LUCK_TILE_CHANCE
	const bonusChance = if chain.Bonuses > 0 then BONUS_STREAK_CHANCE else BONUS_TILE_CHANCE
	if roll < luckChance then
		return "Luck"
	elseif roll < luckChance + bonusChance then
		return "Bonus"
	end
	return "Brainrot"
end

--[[
	The chain after a reel lands on a tile: luck doubles, and a Bonus adds to
	the Bonuses in a row, which anything else ends.
]]
function Module.addRollTile(chain: RollChain, tile: RollTile): RollChain
	return {
		Luck = if tile == "Luck" then math.min(chain.Luck * 2, Module.MaxRollLuck) else chain.Luck,
		Bonuses = if tile == "Bonus" then chain.Bonuses + 1 else 0,
	}
end

--[[
	The brainrot an ultra roll gives, for a roll from 0 to 1: Epic or the best
	of the floor's pool, luck favoring the best.
]]
function Module.rollUltra(floor: number, roll: number, luck: number): string?
	const pool = Module.getPool(floor)
	if not pool then
		return nil
	end
	const epic = ULTRA_WEIGHTS[1]
	const best = ULTRA_WEIGHTS[2] * luck
	return if roll < epic / (epic + best) then pool[#pool - 1] else pool[#pool]
end

function Module.rollBrainrot(floor: number, roll: number, luck: number): string?
	const pool = Module.getPool(floor)
	if not pool then
		return nil
	end
	local below = 0
	for index, chance in Module.getPoolChances(luck) do
		below += chance
		if roll < below then
			return pool[index]
		end
	end
	return pool[#pool]
end

--[[
	What a button on a production floor costs: "Worker1" to "Worker4" or
	"Carrier". Nil for anything else.
]]
function Module.getStaffPrice(floor: number, button: string): number?
	const base = if button == "Carrier"
		then CARRIER_PRICE
		else WORKER_PRICES[tonumber(string.match(button, "^Worker(%d)$")) or 0]
	return if base and Module.getBrainrot(floor)
		then base * STAFF_PRICE_GROWTH ^ (floor - Module.FirstFloor)
		else nil
end

--[[
	What opening a floor costs, or nil for the first one and past the last.
]]
function Module.getFloorPrice(floor: number): number?
	return if floor > Module.FirstFloor and floor <= Module.MaxFloor
		then math.floor(FLOOR_PRICE * FLOOR_PRICE_GROWTH ^ (floor - Module.FirstFloor - 1))
		else nil
end

--[[
	What the next level of an upgrade costs, or nil at its highest level.
]]
function Module.getUpgradePrice(kind: UpgradeKind, level: number): number?
	const upgrade = Module.Upgrades[kind]
	return if level < upgrade.MaxLevel
		then math.floor(upgrade.BaseCost * upgrade.CostGrowth ^ level)
		else nil
end

function Module.getUpgradeMultiplier(kind: UpgradeKind, level: number): number
	return 1 + Module.Upgrades[kind].Step * level
end

function Module.getSlots(level: number): number
	return math.min(Module.SlotsPerUpgrade * (level + 1), Module.MaxSlots)
end

--[[
	What the next set of display slots costs, or nil when all are open.
]]
function Module.getSlotPrice(level: number): number?
	return SLOT_PRICES[level + 1]
end

--[[
	What unlocking the next podium costs when this many are open, or nil when
	all are.
]]
function Module.getPodiumPrice(open: number): number?
	return PODIUM_PRICES[open - Module.StartPodiums + 1]
end

--[[
	Seconds a worker needs for one part. A floor finishes one brainrot in that
	time, because its four workers run side by side.
]]
function Module.getWorkerSeconds(walkSpeed: number, workSpeed: number, floorSpeed: number): number
	return (WALK_SECONDS / walkSpeed + CRAFT_SECONDS / workSpeed) / floorSpeed
end

function Module.getCarrySeconds(walkSpeed: number): number
	return CARRY_SECONDS / walkSpeed
end

function Module.getBeltSpeed(multiplier: number): number
	return BELT_SPEED * multiplier
end

--[[
	The chances of a gold and a diamond brainrot.
]]
function Module.getMutationChances(luck: number, hasDiamond: boolean): (number, number)
	const gold = math.min(GOLD_CHANCE * luck, MAX_MUTATION_CHANCE / 2)
	const diamond = if hasDiamond
		then math.min(DIAMOND_CHANCE * luck, MAX_MUTATION_CHANCE / 2)
		else 0
	return gold, diamond
end

--[[
	The mutation for a roll from 0 to 1.
]]
function Module.getMutation(
	roll: number,
	luck: number,
	hasDiamond: boolean
): BrainrotCatalog.Mutation
	const gold, diamond = Module.getMutationChances(luck, hasDiamond)
	return if roll < diamond then "Diamond" elseif roll < diamond + gold then "Gold" else "Normal"
end

--[[
	Seconds a displayed brainrot waits before a customer takes it.
]]
function Module.getBrowseSeconds(key: string): number
	const entry = BrainrotCatalog.getEntry(key)
	return if entry and entry.Mutation ~= "Normal" then MUTATED_BROWSE_SECONDS else BROWSE_SECONDS
end

--[[
	The share of its usual browse time a customer takes, so customers come as
	fast as the factory ships: shipRate brainrots a second onto slots.
]]
function Module.getBrowseShare(shipRate: number, slots: number): number
	if shipRate <= 0 then
		return 1
	end
	return math.clamp(slots / (shipRate * BROWSE_SECONDS), MIN_BROWSE_SHARE, 1)
end

return Module
