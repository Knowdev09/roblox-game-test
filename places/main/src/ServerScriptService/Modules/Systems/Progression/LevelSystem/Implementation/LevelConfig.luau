--!strict

const LevelSharedService = require("../SystemPackage/LevelSharedService")

-- PLACEHOLDER curve until balanced: see the vault's Config To Ask note.
const settings: LevelSharedService.Settings = {
	ExperienceBase = 20,
	ExperienceGrowth = 1.5,
	ExperienceBonusPerRebirth = 0.1,
	RebirthLevel = 12,
	RebirthLevelStep = 6,
}

return settings
