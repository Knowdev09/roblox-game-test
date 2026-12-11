--!strict

const TitleSharedService = require("../SystemPackage/TitleSharedService")

-- PLACEHOLDER titles from the Titles design until balanced: see the vault's
-- Config To Ask note. Requirement kinds are checked in _TitleUnlocksMediator.
const titles: { TitleSharedService.Title } = {
	{ Key = "Newbie", Name = "Newbie", CashMultiplier = 1 },
	{
		Key = "FactoryWorker",
		Name = "Factory Worker",
		CashMultiplier = 1.05,
		Requirement = { Kind = "TotalEarned", Amount = 10000 },
	},
	{
		Key = "BrainrotBoss",
		Name = "Brainrot Boss",
		CashMultiplier = 1.1,
		Requirement = { Kind = "TotalEarned", Amount = 1000000 },
	},
	{
		Key = "MutationMaster",
		Name = "Mutation Master",
		CashMultiplier = 1.15,
		Requirement = { Kind = "Rebirths", Amount = 3 },
	},
	{
		Key = "BrainrotTycoon",
		Name = "Brainrot Tycoon",
		CashMultiplier = 1.25,
		Requirement = { Kind = "Rebirths", Amount = 10 },
	},
	{
		Key = "Masters",
		Name = "Masters",
		CashMultiplier = 1.1,
		Requirement = { Kind = "Pass", Key = "Masters" },
	},
	{
		Key = "VIP",
		Name = "VIP",
		CashMultiplier = 1,
		Requirement = { Kind = "Pass", Key = "VIP" },
	},
}

return titles
