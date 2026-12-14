--!strict

const ManagerSharedService = require("../SystemPackage/ManagerSharedService")

const ManagerConfig = require("./ManagerConfig")

local Module = {}

-- Runs on both realms: the client shows chances from the weights the server
-- rolls with.
function Module:Init()
	ManagerSharedService:Configure(ManagerConfig)
end

return Module
