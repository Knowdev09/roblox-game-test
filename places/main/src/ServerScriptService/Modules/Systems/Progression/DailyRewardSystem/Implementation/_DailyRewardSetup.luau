--!strict

const DailyRewardSharedService = require("../SystemPackage/DailyRewardSharedService")

const DailyRewardConfig = require("./DailyRewardConfig")

local Module = {}

-- Runs on both realms: the window shows the same rewards and timer.
function Module:Init()
	DailyRewardSharedService:Configure(DailyRewardConfig)
end

return Module
