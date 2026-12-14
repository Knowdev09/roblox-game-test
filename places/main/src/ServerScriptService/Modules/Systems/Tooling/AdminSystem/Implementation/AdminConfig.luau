--!strict

const HOUR = 60 * 60
const DAY = 24 * HOUR

return {
	-- User ids that may use the admin actions. The second admin's id is not
	-- known yet: add it here once the game's owner gives it.
	AdminIds = { 3039420771 } :: { number },

	MaxAnnouncementLength = 200,
	MaxAnnouncementSeconds = 15,

	-- Boosts an admin can start, for a server or all of them. PLACEHOLDER
	-- multipliers: see the vault's Config To Ask note.
	Boosts = {
		Cash = { Name = "2x Cash", Multiplier = 2 },
		Luck = { Name = "2x Luck", Multiplier = 2 },
		MutationLuck = { Name = "2x Mutation Luck", Multiplier = 2 },
	} :: { [string]: { Name: string, Multiplier: number } },
	-- The most time a boost can have left, however often it is extended.
	MaxBoostSeconds = DAY,

	MaxManagersPerGrant = 10,

	-- Events the panel can start, by name. None exist yet.
	Events = {} :: { [string]: { Name: string } },

	-- Highest value an admin can set each of these to.
	DataLimits = {
		Cash = 1e15,
		Rebirths = 1000,
		PlayTime = 10 * 365 * DAY,
		CashPotions = 1000,
		LuckPotions = 1000,
	} :: { [string]: number },

	MaxBanDays = 3650,
	MaxBanReasonLength = 200,
}
