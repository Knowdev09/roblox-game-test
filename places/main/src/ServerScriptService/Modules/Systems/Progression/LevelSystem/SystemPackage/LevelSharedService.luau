--!strict

export type Settings = {
	-- Experience level 1 needs; level L needs ExperienceBase * L ^ ExperienceGrowth.
	ExperienceBase: number,
	ExperienceGrowth: number,
	-- Experience multiplier each rebirth adds: 0.1 is +10%.
	ExperienceBonusPerRebirth: number,
	-- Level the first rebirth needs, and how many more each later one does.
	RebirthLevel: number,
	RebirthLevelStep: number,
}

export type Progress = {
	Level: number,
	Experience: number,
}

local Module = {}
Module.__index = Module

local settings: Settings = {
	ExperienceBase = 1,
	ExperienceGrowth = 1,
	ExperienceBonusPerRebirth = 0,
	RebirthLevel = 1,
	RebirthLevelStep = 0,
}

function Module:Configure(newSettings: Settings)
	settings = newSettings
end

function Module:GetSettings(): Settings
	return settings
end

--[[
	Experience a player at this level needs to reach the next one.
]]
function Module.getRequired(level: number, rules: Settings): number
	return math.floor(rules.ExperienceBase * level ^ rules.ExperienceGrowth)
end

--[[
	The level and leftover experience after gaining amount, passing as many
	levels as it fills.
]]
function Module.addExperience(progress: Progress, amount: number, rules: Settings): Progress
	local level = progress.Level
	local experience = progress.Experience + amount
	while experience >= Module.getRequired(level, rules) do
		experience -= Module.getRequired(level, rules)
		level += 1
	end
	return { Level = level, Experience = experience }
end

--[[
	Level a player with this many rebirths needs for their next rebirth.
]]
function Module.getRebirthLevel(rebirths: number, rules: Settings): number
	return rules.RebirthLevel + rules.RebirthLevelStep * rebirths
end

--[[
	Experience multiplier for a player with this many rebirths.
]]
function Module.getMultiplier(rebirths: number, rules: Settings): number
	return 1 + rules.ExperienceBonusPerRebirth * rebirths
end

--[[
	Level the nth floor bought needs (1 for the first): 3, 6, 10, 15, ...
]]
function Module.getFloorLevel(purchase: number): number
	return (purchase + 1) * (purchase + 2) // 2
end

return Module
