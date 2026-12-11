--!strict

const OfflineEarningsSharedService = require("../SystemPackage/OfflineEarningsSharedService")

-- PLACEHOLDER values from the Game Idea until balanced: see the vault's
-- Config To Ask note.
const settings: OfflineEarningsSharedService.Settings = {
	Rate = 0.3,
	MaxSeconds = 4 * 60 * 60,
	MinimumSeconds = 5 * 60,
}

return settings
