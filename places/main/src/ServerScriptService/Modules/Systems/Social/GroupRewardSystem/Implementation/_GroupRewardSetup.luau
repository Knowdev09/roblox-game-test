--!strict

const GroupRewardSharedService = require("../SystemPackage/GroupRewardSharedService")

const GroupRewardConfig = require("./GroupRewardConfig")

local Module = {}

-- Runs on both realms: the window shows the reward from the same settings.
function Module:Init()
	GroupRewardSharedService:Configure(GroupRewardConfig)
end

return Module
