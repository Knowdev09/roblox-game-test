--!strict

const LevelSharedService = require("../SystemPackage/LevelSharedService")

const LevelConfig = require("./LevelConfig")

local Module = {}

-- Runs on both realms: the HUD and windows show levels from the same settings.
function Module:Init()
	LevelSharedService:Configure(LevelConfig)
end

return Module
