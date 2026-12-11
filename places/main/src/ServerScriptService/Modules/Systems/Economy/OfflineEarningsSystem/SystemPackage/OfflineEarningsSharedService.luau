--!strict

export type Settings = {
	-- Share of the online income earned while away, 0 to 1.
	Rate: number,
	-- Time away past this earns nothing more.
	MaxSeconds: number,
	-- Shorter breaks earn nothing, so a quick rejoin shows no window.
	MinimumSeconds: number,
}

local Module = {}
Module.__index = Module

local settings: Settings = {
	Rate = 0,
	MaxSeconds = 0,
	MinimumSeconds = 0,
}

function Module:Configure(newSettings: Settings)
	settings = newSettings
end

function Module:GetSettings(): Settings
	return settings
end

--[[
	Cash earned while away for awaySeconds at incomePerSecond.
]]
function Module.calculate(awaySeconds: number, incomePerSecond: number, rules: Settings): number
	if awaySeconds < rules.MinimumSeconds or incomePerSecond <= 0 then
		return 0
	end
	return math.floor(math.min(awaySeconds, rules.MaxSeconds) * incomePerSecond * rules.Rate)
end

return Module
