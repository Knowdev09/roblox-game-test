--!strict

const DailyRewardSharedService = require("../SystemPackage/DailyRewardSharedService")

-- PLACEHOLDER rewards copied from the Daily Rewards design until balanced:
-- see the vault's Config To Ask note. Day 7's Mystery Chest is cash until
-- chests exist.
const settings: DailyRewardSharedService.Settings = {
	Rewards = {
		{ Kind = "Cash", Amount = 500 },
		{ Kind = "Cash", Amount = 1000 },
		{ Kind = "Boost", Key = "Cash", Amount = 15 * 60 },
		{ Kind = "Cash", Amount = 5000 },
		{ Kind = "Boost", Key = "Luck", Amount = 15 * 60 },
		{ Kind = "Cash", Amount = 25000 },
		{ Kind = "Cash", Amount = 50000 },
	},
	CooldownSeconds = 20 * 60 * 60,
	ResetAfterSeconds = nil,
}

return settings
