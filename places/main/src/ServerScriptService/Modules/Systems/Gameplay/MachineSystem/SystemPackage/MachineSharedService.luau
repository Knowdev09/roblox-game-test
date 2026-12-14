--!strict

--[[
	The three machines in the headquarters: the mutation machine, the daily
	wheel and the brainrot capsules. The windows show the same chances the
	server rolls with.
]]

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

export type Prize = { Reward: RewardTypes.Reward, Chance: number }

local Module = {}
Module.__index = Module

-- PLACEHOLDERS: every number below waits on the vault's Config To Ask.

-- Mutating costs a share of what the brainrot sells for, so it can't print
-- cash with expensive ones.
const MUTATE_MINIMUM_PRICE = 2_500
const MUTATE_WORTH_SHARE = 0.2
const MUTATE_GOLD_CHANCE = 0.05
const MUTATE_DIAMOND_CHANCE = 0.01
Module.DiamondRebirths = 1

-- The average capsule brainrot sells for about 11,000.
Module.CapsulePrice = 25_000
Module.CapsuleChances = {
	{ Rarity = "Common", Chance = 0.6 },
	{ Rarity = "Rare", Chance = 0.3 },
	{ Rarity = "Epic", Chance = 0.09 },
	{ Rarity = "Legendary", Chance = 0.01 },
}

Module.SpinCooldownSeconds = 24 * 60 * 60
Module.Prizes = {
	{ Reward = { Kind = "Cash", Amount = 1_000 }, Chance = 0.35 },
	{ Reward = { Kind = "Cash", Amount = 2_500 }, Chance = 0.25 },
	{ Reward = { Kind = "Cash", Amount = 5_000 }, Chance = 0.15 },
	{ Reward = { Kind = "Boost", Key = "Cash", Amount = 15 * 60 }, Chance = 0.12 },
	{ Reward = { Kind = "Boost", Key = "Luck", Amount = 15 * 60 }, Chance = 0.1 },
	{ Reward = { Kind = "Cash", Amount = 25_000 }, Chance = 0.03 },
} :: { Prize }

-- The products that use a machine for Robux.
Module.SpinProduct = "SpinAgain"
Module.CapsuleProduct = "MysteryCapsule"

-- Which entry a roll from 0 to 1 lands on.
local function pick(chances: { any }, roll: number): number
	local left = roll
	for index, entry in chances do
		left -= entry.Chance
		if left < 0 then
			return index
		end
	end
	return #chances
end

--[[
	What one try with this brainrot costs.
]]
function Module.getMutatePrice(key: string): number
	const worth = BrainrotCatalog.worth(key) or 0
	return math.max(MUTATE_MINIMUM_PRICE, math.ceil(worth * MUTATE_WORTH_SHARE))
end

--[[
	The chances that a brainrot becomes gold and diamond. 0 for a mutation it
	has, one worth less, and one the player has not unlocked.
]]
function Module.getMutateChances(key: string, rebirths: number): (number, number)
	const entry = BrainrotCatalog.getEntry(key)
	if not entry or entry.Mutation == "Diamond" then
		return 0, 0
	end
	return if entry.Mutation == "Normal" then MUTATE_GOLD_CHANCE else 0,
		if rebirths >= Module.DiamondRebirths then MUTATE_DIAMOND_CHANCE else 0
end

--[[
	The key of the brainrot after a try with a roll from 0 to 1. The same key
	when nothing happened.
]]
function Module.rollMutation(key: string, rebirths: number, roll: number): string
	const entry = BrainrotCatalog.getEntry(key)
	const gold, diamond = Module.getMutateChances(key, rebirths)
	if entry and roll < diamond then
		return BrainrotCatalog.entryKey("Diamond", entry.Name)
	elseif entry and roll < diamond + gold then
		return BrainrotCatalog.entryKey("Gold", entry.Name)
	end
	return key
end

--[[
	The brainrot in a capsule, for two rolls from 0 to 1: its rarity, and which
	one of that rarity.
]]
function Module.rollCapsule(rarityRoll: number, brainrotRoll: number): string
	const rarity = Module.CapsuleChances[pick(Module.CapsuleChances, rarityRoll)].Rarity
	const names = {}
	for _, brainrot in BrainrotCatalog.Brainrots do
		if brainrot.Rarity == rarity then
			table.insert(names, brainrot.Name)
		end
	end
	const index = math.min(math.floor(brainrotRoll * #names) + 1, #names)
	return BrainrotCatalog.entryKey("Normal", names[index])
end

--[[
	The number of the prize for a roll from 0 to 1.
]]
function Module.rollPrize(roll: number): number
	return pick(Module.Prizes, roll)
end

--[[
	Seconds until the next free spin, 0 when it is ready.
]]
function Module.getSpinSecondsLeft(lastSpin: number, now: number): number
	return math.max(lastSpin + Module.SpinCooldownSeconds - now, 0)
end

return Module
