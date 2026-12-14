--!strict

const RebirthSharedService = require("../SystemPackage/RebirthSharedService")

export type Config = RebirthSharedService.Settings & {
	-- Brainrots a rebirth takes, of any kind in this mutation.
	BrainrotMutation: string,
	BrainrotCount: number,
	-- Mutation luck each rebirth adds: 0.01 is +1%.
	LuckPerRebirth: number,
}

-- PLACEHOLDER values from the Rebirth design until balanced: see the vault's
-- Config To Ask note.
const settings: Config = {
	BaseCost = 10000,
	CostGrowth = 3,
	StarterCash = 500,
	BrainrotMutation = "Gold",
	BrainrotCount = 1,
	LuckPerRebirth = 0.01,
}

return settings
