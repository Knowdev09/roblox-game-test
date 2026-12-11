--!strict

const RebirthSharedService = require("../SystemPackage/RebirthSharedService")

const RebirthConfig = require("./RebirthConfig")

local Module = {}

-- Runs on both realms: the Rebirth window shows the cost from the same settings.
function Module:Init()
	RebirthSharedService:Configure(RebirthConfig)
end

return Module
