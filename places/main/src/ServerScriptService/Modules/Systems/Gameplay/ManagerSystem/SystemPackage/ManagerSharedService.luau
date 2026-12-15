--!strict

--[[
	The rules of managers: which one a pack gives, and which floor each one
	works on. A player owns copies of managers; each copy works on one floor
	at most, and each floor has one manager at most.
]]

export type BoostKind = "Speed" | "Luck" | "Value"
export type Manager = {
	-- Its id in player data, and the name of its model in
	-- ReplicatedStorage.Managers. Never change the key of a manager live
	-- players own.
	Key: string,
	Name: string,
	-- The uploaded model, whose thumbnail is the manager's picture.
	ModelId: number,
	Rarity: string,
	-- What it adds to its floor: 0.25 is +25%. A missing kind adds nothing.
	Boosts: { [BoostKind]: number? },
	-- How often a pack gives it, next to the weights of the others. 0 keeps
	-- it out of packs.
	Weight: number,
}
export type Saved = {
	-- Copies owned, by manager key.
	Owned: { [string]: number },
	-- Manager key by floor. Floors are text, because saved data cannot hold
	-- a list with gaps.
	Assigned: { [string]: string },
}

local Module = {}
Module.__index = Module

-- The lowest floor a manager can work on: floor 1 is the headquarters, which
-- makes no brainrots.
Module.FirstFloor = 2

local managers: { Manager } = {}

function Module:Configure(newManagers: { Manager })
	managers = newManagers
end

function Module:GetManagers(): { Manager }
	return managers
end

function Module:GetManager(key: string): Manager?
	for _, manager in managers do
		if manager.Key == key then
			return manager
		end
	end
	return nil
end

--[[
	The manager's picture: a thumbnail of its model.
]]
function Module.picture(manager: Manager): string
	return `rbxthumb://type=Asset&id={manager.ModelId}&w=150&h=150`
end

--[[
	The managers packs can give.
]]
function Module:GetPackManagers(): { Manager }
	const list = {}
	for _, manager in managers do
		if manager.Weight > 0 then
			table.insert(list, manager)
		end
	end
	return list
end

local function totalWeight(list: { Manager }): number
	local total = 0
	for _, manager in list do
		total += manager.Weight
	end
	return total
end

--[[
	The chance of a manager in one pack, from 0 to 1. Show players this: it
	comes from the same weights the server rolls with.
]]
function Module.chance(list: { Manager }, key: string): number
	for _, manager in list do
		if manager.Key == key then
			return manager.Weight / totalWeight(list)
		end
	end
	return 0
end

--[[
	The manager a pack gives for a roll from 0 up to 1.
]]
function Module.pick(list: { Manager }, roll: number): Manager
	local remaining = roll * totalWeight(list)
	for _, manager in list do
		remaining -= manager.Weight
		if remaining < 0 then
			return manager
		end
	end
	return list[#list]
end

--[[
	How many copies of a manager work on no floor.
]]
function Module.countFree(saved: Saved, key: string): number
	local count = saved.Owned[key] or 0
	for _, assigned in saved.Assigned do
		if assigned == key then
			count -= 1
		end
	end
	return count
end

--[[
	The floors with the manager put on one, replacing who was there. A free
	copy is used first; without one, the copy on the lowest floor moves.
	Returns nil when the player does not own the manager.
]]
function Module.withAssigned(saved: Saved, floor: number, key: string): { [string]: string }?
	if (saved.Owned[key] or 0) < 1 then
		return nil
	end
	const assigned = table.clone(saved.Assigned)
	if assigned[tostring(floor)] == key then
		return assigned
	end
	if Module.countFree(saved, key) < 1 then
		local lowest = math.huge
		for otherFloor, other in assigned do
			if other == key then
				lowest = math.min(lowest, tonumber(otherFloor) or math.huge)
			end
		end
		assigned[tostring(lowest)] = nil
	end
	assigned[tostring(floor)] = key
	return assigned
end

--[[
	Saved managers made safe to use: broken counts dropped, and no more
	copies at work than the player owns. A manager the config no longer lists
	stays owned, so a paid one is never lost.
]]
function Module.normalize(value: any): Saved
	const source = if typeof(value) == "table" then value else {}
	const saved: Saved = { Owned = {}, Assigned = {} }
	for key, count in if typeof(source.Owned) == "table" then source.Owned else {} do
		if typeof(key) == "string" and typeof(count) == "number" and count >= 1 then
			saved.Owned[key] = math.floor(count)
		end
	end
	for floor, key in if typeof(source.Assigned) == "table" then source.Assigned else {} do
		if
			typeof(floor) == "string"
			and tonumber(floor)
			and typeof(key) == "string"
			and Module.countFree(saved, key) > 0
		then
			saved.Assigned[floor] = key
		end
	end
	return saved
end

return Module
