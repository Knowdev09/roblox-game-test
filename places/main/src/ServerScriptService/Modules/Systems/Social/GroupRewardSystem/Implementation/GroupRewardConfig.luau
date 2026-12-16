--!strict

const GroupRewardSharedService = require("../SystemPackage/GroupRewardSharedService")

-- PLACEHOLDER GroupId until the group exists: see the vault's Config To Ask
-- note. The reward is 5 minutes of income, at least $5K (G approved).
const settings: GroupRewardSharedService.Settings = {
	GroupId = 0,
	Rewards = { { Kind = "IncomeCash", Amount = 5 * 60, Minimum = 5000 } },
}

return settings
