--!strict

-- PLACEHOLDER: every id is 0 until the passes and products are made on the
-- Creator Dashboard. Ids also go in the vault's Asset Registry.
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

type Reward = RewardTypes.Reward
type Config = {
	Passes: { [string]: number },
	Products: { [string]: number },
	Bundles: { [string]: { string } },
	PassGifts: { [string]: string },
	PassRewards: { [string]: { Reward } },
	Potions: { [string]: { Boost: string, Seconds: number } },
	CashBundles: { [string]: { Minutes: number, MinimumCash: number } },
	StarterPack: { Reward },
}

const CONFIG: Config = {
	Passes = {
		VIP = 0,
		DoubleCash = 0,
		DoubleLuck = 0,
		Masters = 0,
		Steal = 0,
	},

	Products = {
		CashPotion15 = 0,
		CashPotion30 = 0,
		LuckPotion15 = 0,
		LuckPotion30 = 0,
		Cash5 = 0,
		Cash30 = 0,
		Cash120 = 0,
		StarterPack = 0,
		OfflineEarnings2x = 0,
		GiftVIP = 0,
		GiftDoubleCash = 0,
		GiftDoubleLuck = 0,
		GiftMasters = 0,
		GiftSteal = 0,
	},

	-- Owning a bundle pass counts as owning each pass listed.
	Bundles = {
		Masters = { "VIP", "DoubleCash", "DoubleLuck" },
	},

	-- Gift product key to the pass it gives.
	PassGifts = {
		GiftVIP = "VIP",
		GiftDoubleCash = "DoubleCash",
		GiftDoubleLuck = "DoubleLuck",
		GiftMasters = "Masters",
		GiftSteal = "Steal",
	},

	-- Given once, the first time the player owns the pass (bought or gifted).
	PassRewards = {
		Masters = { { Kind = "Cash", Amount = 50000 } },
	},

	-- Potion product key to the boost it adds and for how many seconds.
	Potions = {
		CashPotion15 = { Boost = "Cash", Seconds = 15 * 60 },
		CashPotion30 = { Boost = "Cash", Seconds = 30 * 60 },
		LuckPotion15 = { Boost = "Luck", Seconds = 15 * 60 },
		LuckPotion30 = { Boost = "Luck", Seconds = 30 * 60 },
	},

	-- Cash bundle product key to the minutes of income it gives. A player
	-- with little income gets at least MinimumCash.
	CashBundles = {
		Cash5 = { Minutes = 5, MinimumCash = 1000 },
		Cash30 = { Minutes = 30, MinimumCash = 5000 },
		Cash120 = { Minutes = 120, MinimumCash = 20000 },
	},

	-- As the StarterPack window shows; its Gold brainrot waits on the
	-- brainrot system.
	StarterPack = {
		{ Kind = "Cash", Amount = 25000 },
		{ Kind = "Boost", Key = "Luck", Amount = 30 * 60 },
	},
}

return CONFIG
