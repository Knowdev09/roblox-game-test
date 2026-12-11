--!strict

--[[
	How a title is unlocked. Kind names a check the game registers on the
	server, such as "Rebirths" with an Amount, or "Pass" with a Key.
]]
export type Requirement = {
	Kind: string,
	Amount: number?,
	Key: string?,
}

export type Title = {
	Key: string,
	-- Shown in the Titles window and above the player.
	Name: string,
	-- Earnings multiplier while equipped; 1 for none.
	CashMultiplier: number,
	-- nil: every player owns it from the start.
	Requirement: Requirement?,
}

-- Player attribute holding the equipped title's name, for overhead tags.
const EQUIPPED_ATTRIBUTE = "Title"

local Module = {}
Module.__index = Module

Module.EQUIPPED_ATTRIBUTE = EQUIPPED_ATTRIBUTE

local titles: { Title } = {}

--[[
	Sets every title, in the order the Titles window lists them.
]]
function Module:SetTitles(newTitles: { Title })
	titles = newTitles
end

function Module:GetTitles(): { Title }
	return titles
end

function Module:GetTitle(key: string): Title?
	for _, title in titles do
		if title.Key == key then
			return title
		end
	end
	return nil
end

return Module
