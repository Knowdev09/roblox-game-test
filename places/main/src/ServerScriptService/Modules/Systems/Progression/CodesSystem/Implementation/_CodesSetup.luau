--!strict

const CodesServerService = require("../SystemPackage/CodesServerService")

const CodesConfig = require("./CodesConfig")

local Module = {}

function Module:Init()
	CodesServerService:SetCodes(CodesConfig)
end

return Module
