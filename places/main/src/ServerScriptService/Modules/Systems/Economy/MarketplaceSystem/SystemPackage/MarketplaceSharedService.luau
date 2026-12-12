--!strict

--[[
	The ids of the game's passes and developer products, by key, for both
	realms. A setup registers them from the game's config.
]]

-- What came of asking to gift someone: Ready means the purchase can start.
export type GiftOutcome = "Ready" | "Self" | "Owned" | "NotFound" | "TryAgain"
export type FindOutcome = "Found" | "Self" | "NotFound" | "TryAgain"
-- Someone found by username, in any server or offline.
export type GiftReceiver = {
	UserId: number,
	Name: string,
	DisplayName: string,
	-- Whether they already own the pass being gifted.
	IsOwner: boolean,
}

const MAX_USERNAME_LENGTH = 20

local Module = {}
Module.__index = Module

-- Player attribute set true on the server when the player owns a pass.
Module.PASS_ATTRIBUTE_PREFIX = "OwnsPass_"

const passIds: { [string]: number } = {}
const productIds: { [string]: number } = {}
const productKeys: { [number]: string } = {}
const passKeys: { [number]: string } = {}

--[[
	A typed username without spaces around it or a leading @, or nil for text
	that can't be one.
]]
function Module.normalizeUsername(input: string): string?
	const username = string.match(input, "^%s*@?([%w_]+)%s*$")
	return if username and #username <= MAX_USERNAME_LENGTH then username else nil
end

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
