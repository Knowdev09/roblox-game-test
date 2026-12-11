--!strict

--[[
	The ids of the game's passes and developer products, by key, for both
	realms. A setup registers them from the game's config.
]]

local Module = {}
Module.__index = Module

-- Player attribute set true on the server when the player owns a pass.
Module.PASS_ATTRIBUTE_PREFIX = "OwnsPass_"

const passIds: { [string]: number } = {}
const productIds: { [string]: number } = {}
const productKeys: { [number]: string } = {}
const passKeys: { [number]: string } = {}

function Module:RegisterPass(key: string, id: number)
	passIds[key] = id
	passKeys[id] = key
end

function Module:RegisterProduct(key: string, id: number)
	productIds[key] = id
	productKeys[id] = key
end

--[[
	The pass's id, or nil if it is unknown or not set up yet (id 0).
]]
function Module:GetPassId(key: string): number?
	const id = passIds[key]
	return if id and id ~= 0 then id else nil
end

function Module:GetProductId(key: string): number?
	const id = productIds[key]
	return if id and id ~= 0 then id else nil
end

function Module:GetPassKey(id: number): string?
	return passKeys[id]
end

function Module:GetProductKey(id: number): string?
	return productKeys[id]
end

function Module:GetPassKeys(): { string }
	const keys = {}
	for key in passIds do
		table.insert(keys, key)
	end
	return keys
end

return Module
