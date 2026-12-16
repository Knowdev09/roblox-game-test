--!strict

-- DataSystem's services require this module at this path. Values must be
-- JSON-safe: no Instances, Vector3s, or CFrames. Only add fields; never
-- rename or remove one live players already have.
local Module = {
	Coins = 0,
	-- Premium currency. No source yet; packs and rewards will grant it.
	Diamonds = 0,
	-- Every coin ever earned, for the cash leaderboard. Spending never lowers it.
	TotalEarned = 0,
	-- CashSystem: most cash earned per second since the last rebirth.
	BestIncome = 0,
	-- Seconds played, for the time played leaderboard.
	PlayTime = 0,
	Rebirths = 0,

	-- MarketplaceSystem: PurchaseIds already granted, newest last.
	Receipts = {} :: { string },
	-- MarketplaceSystem: passes received as gifts, by pass key.
	GiftedPasses = {} :: { [string]: boolean },
	-- MarketplaceSystem: UserId the next bought gift goes to, by gift product.
	GiftTargets = {} :: { [string]: number },
	-- MarketplaceSystem: UserId of each bought gift not delivered yet, by
	-- PurchaseId, so a purchase Roblox retries still reaches them.
	GiftPurchases = {} :: { [string]: number },
	-- MarketplaceSystem: passes whose one-time reward was given, by pass key.
	PassRewardsGiven = {} :: { [string]: boolean },

	-- StealSystem: entry key of the brainrot last picked to steal, by product.
	PendingSteals = {} :: { [string]: string },

	-- BoostSystem: seconds left on each timed boost, by boost key.
	Boosts = {} :: { [string]: number },
	-- BoostSystem: potion doses bought and not used yet, by boost key.
	Potions = {} :: { [string]: number },

	-- DailyRewardSystem: rewards claimed so far and when (os.time) the last was.
	DailyReward = {
		Claimed = 0,
		LastClaim = 0,
	},

	-- CodesSystem: codes redeemed, in upper case.
	RedeemedCodes = {} :: { [string]: boolean },

	GroupRewardClaimed = false,

	-- OfflineEarningsSystem.
	OfflineEarnings = {
		-- When (os.time) the player was last seen, and their income then.
		LastSeen = 0,
		LastIncomePerSecond = 0,
		-- Earned while away and not collected yet.
		Pending = 0,
		AwaySeconds = 0,
	},

	-- SettingsSystem: one switch per row of the Settings window.
	Settings = {
		Music = true,
		SoundEffects = true,
		LowGraphics = false,
		HideOtherPlots = false,
		Notifications = true,
	},

	-- TitleSystem: unlocked titles by key, those the player has looked at since,
	-- and the one shown ("" for none).
	Titles = {
		Owned = {} :: { [string]: boolean },
		Seen = {} :: { [string]: boolean },
		Equipped = "",
	},

	-- IndexSystem: brainrots seen, and those whose reward was claimed.
	Index = {
		Discovered = {} :: { [string]: boolean },
		Claimed = {} :: { [string]: boolean },
	},

	-- InventorySystem: items by key (a brainrot and mutation), and what the
	-- player arranged. The tool in their hand is not saved.
	Inventory = {
		-- ObtainedAt is when (os.time) the player got the first of the stack.
		Stacks = {} :: { [string]: { Count: number, ObtainedAt: number } },
		-- The item key in each slot, "" for an empty one.
		Hotbar = { "", "", "", "", "", "" },
		Favorites = {} :: { [string]: boolean },
	},

	-- ManagerSystem: copies owned by manager key, and the manager on each floor
	-- by floor number as text.
	Managers = {
		Owned = {} :: { [string]: number },
		Assigned = {} :: { [string]: string },
	},

	-- FactorySystem. A rebirth starts all of it over, except Made, the podiums
	-- and the roll fields.
	Factory = {
		Built = false,
		-- The highest floor open. Floor 2 comes with the factory.
		Floors = 2,
		-- Workers and carriers by floor and button, such as "2/Worker1".
		Hired = {} :: { [string]: boolean },
		-- Levels bought on the upgrade board, and display slot sets.
		Upgrades = {
			WorkerSpeed = 0,
			WalkSpeed = 0,
			Price = 0,
			ConveyorSpeed = 0,
		},
		SlotLevel = 0,
		-- Entry keys on the display room's podiums, by podium number ("1"),
		-- and how many podiums past the first few are unlocked.
		Podiums = {} :: { [string]: string },
		PodiumLevel = 0,
		-- Brainrots ever made.
		Made = 0,
		-- Roll tokens the belts delivered and not spent yet, kept on rebirth,
		-- and the floor whose pool the player rolls (0 for their highest).
		RollTokens = 0,
		RollFloor = 0,
	},

	-- MarketplaceSystem: whether the one-time Starter Pack was bought.
	StarterPackBought = false,

	-- TutorialSystem: steps done.
	TutorialStep = 0,

	-- MachineSystem: when (os.time) the last free spin was.
	LastSpin = 0,

	-- LevelSystem: the player's level and the experience earned toward the
	-- next one. A rebirth keeps both.
	Level = 1,
	Experience = 0,

	-- ProfileSystem: what the player chose to show on their profile. The bio
	-- is stored already filtered for everyone to read. BannerColor indexes
	-- ProfileSharedService.BannerColors; Showcase holds item keys, "" empty.
	Profile = {
		Bio = "",
		BannerColor = 1,
		Showcase = { "", "", "" },
	},

	-- PlotLikeSystem: likes and dislikes others gave this player's plot, and
	-- the vote this player gave each plot owner, by owner user id.
	PlotVotes = {
		Likes = 0,
		Dislikes = 0,
		Given = {} :: { [string]: string },
	},
}

export type Data = typeof(Module)

return Module
