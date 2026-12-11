--!strict

const TitleSharedService = require("../SystemPackage/TitleSharedService")

const TitleConfig = require("./TitleConfig")

local Module = {}

-- Runs on both realms: the Titles window lists the same titles.
function Module:Init()
	TitleSharedService:SetTitles(TitleConfig)
end

return Module
