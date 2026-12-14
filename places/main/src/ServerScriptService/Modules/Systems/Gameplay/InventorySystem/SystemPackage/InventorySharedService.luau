--!strict

--[[
	The inventory's rules. The server runs them to change saved data; the
	client runs the same ones to show a change before the server answers.
	An item is known only by its key, which the game gives meaning to.
]]

export type Stack = {
	Count: number,
	-- When (os.time) the player got the first of the stack.
	ObtainedAt: number,
}
export type Inventory = {
	Stacks: { [string]: Stack },
	Hotbar: { string },
	Favorites: { [string]: boolean },
}

local Module = {}

Module.HotbarSize = 6
Module.EmptySlot = ""
-- Player attribute with the key of the item in their hand.
Module.HeldAttribute = "HeldItem"
-- Player attribute with how far that item reaches above the middle of their
-- head, in studs.
Module.HeldTopAttribute = "HeldItemTop"

function Module.isSlot(value: unknown): boolean
	return typeof(value) == "number"
		and value % 1 == 0
		and value >= 1
		and value <= Module.HotbarSize
end

--[[
	The hotbar slot an item is in, or nil.
]]
function Module.findSlot(hotbar: { string }, key: string): number?
	return if key == Module.EmptySlot then nil else table.find(hotbar, key)
end

--[[
	The hotbar with an item put in a slot, replacing what was there. An item
	has one slot at most, so it leaves the one it was in.
]]
function Module.withSlot(hotbar: { string }, slot: number, key: string): { string }
	const changed = table.clone(hotbar)
	const current = Module.findSlot(hotbar, key)
	if current then
		changed[current] = Module.EmptySlot
	end
	changed[slot] = key
	return changed
end

function Module.withSwap(hotbar: { string }, first: number, second: number): { string }
	const changed = table.clone(hotbar)
	changed[first], changed[second] = hotbar[second], hotbar[first]
	return changed
end

local function isCount(value: unknown): boolean
	return typeof(value) == "number" and value >= 1 and value % 1 == 0 and value < math.huge
end

--[[
	A saved inventory made safe to use, whatever version it was saved by:
	missing parts filled in, broken stacks dropped, and a hotbar of exactly
	HotbarSize slots that each hold a different item the player has.
]]
function Module.normalize(saved: any): Inventory
	const source = if typeof(saved) == "table" then saved else {}

	const stacks: { [string]: Stack } = {}
	for key, stack in if typeof(source.Stacks) == "table" then source.Stacks else {} do
		if typeof(key) == "string" and typeof(stack) == "table" and isCount(stack.Count) then
			stacks[key] = {
				Count = stack.Count,
				ObtainedAt = if typeof(stack.ObtainedAt) == "number" then stack.ObtainedAt else 0,
			}
		end
	end

	const savedHotbar = if typeof(source.Hotbar) == "table" then source.Hotbar else {}
	const hotbar = table.create(Module.HotbarSize, Module.EmptySlot)
	for slot = 1, Module.HotbarSize do
		const key = savedHotbar[slot]
		if typeof(key) == "string" and stacks[key] and not table.find(hotbar, key) then
			hotbar[slot] = key
		end
	end

	const favorites: { [string]: boolean } = {}
	for key, isFavorite in if typeof(source.Favorites) == "table" then source.Favorites else {} do
		if typeof(key) == "string" and isFavorite == true then
			favorites[key] = true
		end
	end

	return { Stacks = stacks, Hotbar = hotbar, Favorites = favorites }
end

return Module
