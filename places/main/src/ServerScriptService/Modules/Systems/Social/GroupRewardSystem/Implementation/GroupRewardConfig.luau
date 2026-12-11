--!strict

const GroupRewardSharedService = require("../SystemPackage/GroupRewardSharedService")

-- PLACEHOLDER until the group exists and the reward is balanced: see the
-- vault's Config To Ask note.
const settings: GroupRewardSharedService.Settings = {
	GroupId = 0,
	Rewards = { { Kind = "Cash", Amount = 2500 } },
}

return settings
