--!strict

const OfflineEarningsSharedService = require("../SystemPackage/OfflineEarningsSharedService")

const OfflineEarningsConfig = require("./OfflineEarningsConfig")

local Module = {}

-- Runs on both realms: the window shows the cap from the same settings.
function Module:Init()
	OfflineEarningsSharedService:Configure(OfflineEarningsConfig)
end

return Module
