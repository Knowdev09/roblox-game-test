--!strict

export type Settings = {
	-- Cash the first rebirth costs.
	BaseCost: number,
	-- Each rebirth costs this many times the one before.
	CostGrowth: number,
	-- Cash a player starts with after every rebirth.
	StarterCash: number,
}

local Module = {}
Module.__index = Module

local settings: Settings = {
	BaseCost = 0,
	CostGrowth = 1,
	StarterCash = 0,
}

function Module:Configure(newSettings: Settings)
	settings = newSettings
end

function Module:GetSettings(): Settings
	return settings
end

--[[
	Cash the next rebirth costs for a player with this many rebirths.
]]
function Module.getCost(rebirths: number, rules: Settings): number
	return math.floor(rules.BaseCost * rules.CostGrowth ^ rebirths)
end

return Module
