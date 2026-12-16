--!strict

-- Every pass and product costs 1 Robux for testing until G sets prices. The
-- shop reads each price from Roblox.
-- Ids also go in the vault's Asset Registry.
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

type Reward = RewardTypes.Reward
type Config = {
	Passes: { [string]: number },
	Products: { [string]: number },
	Bundles: { [string]: { string } },
	PassGifts: { [string]: string },
	ProductGifts: { [string]: string },
	ManagerPacks: { [string]: number },
	PassRewards: { [string]: { Reward } },
	Potions: { [string]: { Boost: string, Seconds: number } },
	PotionDoseSeconds: number,
	CashBundles: { [string]: { Minutes: number, MinimumCash: number } },
	CashMinimumGrowth: number,
	StarterPack: { Reward },
	VipCashMultiplier: number,
	VipDailyRewardMultiplier: number,
}

const CONFIG: Config = {
	Passes = {
		VIP = 2117444638,
		DoubleCash = 2117564894,
		DoubleLuck = 2117108610,
		Masters = 2116526704,
		Steal = 2118158637,
	},

	Products = {
		CashPotion15 = 3743331065,
		CashPotion30 = 3743331069,
		LuckPotion15 = 3743331074,
		LuckPotion30 = 3743331076,
		Cash5 = 3743331081,
		Cash30 = 3743331085,
		Cash120 = 3743331091,
		StarterPack = 3743331093,
		OfflineEarnings2x = 3743331102,
		GiftVIP = 3743331105,
		GiftDoubleCash = 3743331109,
		GiftDoubleLuck = 3743331113,
		GiftMasters = 3743331117,
		GiftSteal = 3743331121,
		ManagerPack1 = 3745950046,
		ManagerPack3 = 3745944094,
		ManagerPack5 = 3745944128,
		GiftManagerPack1 = 3745950062,
		GiftManagerPack3 = 3745944193,
		GiftManagerPack5 = 3745944215,
		GiftCash5 = 3745950079,
		GiftCash30 = 3745950107,
		GiftCash120 = 3745944304,
		Steal1 = 3745991449,
		Steal2 = 3745991455,
		Steal3 = 3745991462,
		Steal4 = 3745991469,
		Steal5 = 3745991482,
		SpinAgain = 3745991491,
		MysteryCapsule = 3745991498,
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

	-- Gift product key to the product whose reward the receiver gets.
	ProductGifts = {
		GiftManagerPack1 = "ManagerPack1",
		GiftManagerPack3 = "ManagerPack3",
		GiftManagerPack5 = "ManagerPack5",
		GiftCash5 = "Cash5",
		GiftCash30 = "Cash30",
		GiftCash120 = "Cash120",
	},

	-- Pack product key to how many packs it opens. The odds are ManagerConfig's
	-- weights.
	ManagerPacks = {
		ManagerPack1 = 1,
		ManagerPack3 = 3,
		ManagerPack5 = 5,
	},

	-- Given once, the first time the player owns the pass (bought or gifted).
	PassRewards = {
		-- 15 minutes of the player's best income, at least $50K.
		Masters = { { Kind = "IncomeCash", Amount = 15 * 60 } },
	},

	-- Potion product key to the boost it adds and for how many seconds.
	Potions = {
		CashPotion15 = { Boost = "Cash", Seconds = 15 * 60 },
		CashPotion30 = { Boost = "Cash", Seconds = 30 * 60 },
		LuckPotion15 = { Boost = "Luck", Seconds = 15 * 60 },
		LuckPotion30 = { Boost = "Luck", Seconds = 30 * 60 },
	},

	-- Bought potions are stored as doses of this long, used one at a time
	-- from the Shop: a 30 minute potion is two doses.
	PotionDoseSeconds = 15 * 60,

	-- Cash bundle product key to the minutes of income it gives; see
	-- cashBundleAmount. MinimumCash is for a player who never rebirthed.
	CashBundles = {
		Cash5 = { Minutes = 5, MinimumCash = 1000 },
		Cash30 = { Minutes = 30, MinimumCash = 5000 },
		Cash120 = { Minutes = 120, MinimumCash = 20000 },
	},
	-- PLACEHOLDER: what each rebirth multiplies MinimumCash by.
	CashMinimumGrowth = 2,

	-- Keep in sync with the StarterPackPopup design's reward cards, which show
	-- these as fixed text.
	StarterPack = {
		{ Kind = "Cash", Amount = 25000 },
		{ Kind = "Boost", Key = "Luck", Amount = 30 * 60 },
		{ Kind = "Manager", Key = "PinguinoGraffettino", Amount = 1 },
		{ Kind = "Boost", Key = "Cash", Amount = 30 * 60 },
	},

	-- VIP perks; its chat tag and gold name are in the Social systems.
	VipCashMultiplier = 1.5,
	VipDailyRewardMultiplier = 2,
}

return CONFIG
