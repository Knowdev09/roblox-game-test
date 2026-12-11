--!strict

const RebirthSharedService = require("../SystemPackage/RebirthSharedService")

-- PLACEHOLDER values from the Rebirth design until balanced: see the vault's
-- Config To Ask note. The brainrot requirement comes with production.
const settings: RebirthSharedService.Settings = {
	BaseCost = 10000,
	CostGrowth = 3,
	StarterCash = 500,
}

return settings
