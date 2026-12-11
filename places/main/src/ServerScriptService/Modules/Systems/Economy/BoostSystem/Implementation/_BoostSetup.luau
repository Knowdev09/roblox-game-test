--!strict

const BoostServerService = require("../SystemPackage/BoostServerService")

const BoostConfig = require("./BoostConfig")

local Module = {}

function Module:Init()
	for key, multiplier in BoostConfig do
		BoostServerService:RegisterBoost(key, multiplier)
	end
end

return Module
