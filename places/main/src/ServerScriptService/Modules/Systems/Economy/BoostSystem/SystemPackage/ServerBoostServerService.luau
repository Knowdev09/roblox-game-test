--!strict

--[[
	Boosts for everyone in this server, or in every server. They run by the
	clock, whoever is online, apart from the timed boosts players own.

	Global ones are kept in a memory store, so servers that start later have
	them too; a message makes running servers read it at once.
]]

const MemoryStoreService = game:GetService("MemoryStoreService")
const MessagingService = game:GetService("MessagingService")

const MAP_NAME = "GlobalBoosts"
const MAP_KEY = "EndsAt"
const TOPIC = "GlobalBoostsChanged"
-- Also read this often, in case a message was lost.
const REFRESH_SECONDS = 60

export type Scope = "Server" | "Global"

local Module = {}

-- Attribute on workspace with the os.time each boost ends, for the client.
Module.AttributePrefix = "ServerBoost_"

const multipliers: { [string]: number } = {}
local maxSeconds = 0
-- When (os.time) each boost ends, by boost key.
const endsAt: { Server: { [string]: number }, Global: { [string]: number } } =
	{ Server = {}, Global = {} }

local function showOnClients()
	for key in multipliers do
		const last = math.max(endsAt.Server[key] or 0, endsAt.Global[key] or 0)
		workspace:SetAttribute(
			Module.AttributePrefix .. key,
			if last > os.time() then last else nil
		)
	end
end

function Module:Configure(boosts: { [string]: number }, newMaxSeconds: number)
	for key, multiplier in boosts do
		multipliers[key] = multiplier
	end
	maxSeconds = newMaxSeconds
end

function Module:GetSecondsLeft(scope: Scope, key: string): number
	return math.max((endsAt[scope][key] or 0) - os.time(), 0)
end

--[[
	The boost's multiplier while it runs here, else 1. A server boost and a
	global one of the same kind count once.
]]
function Module:GetMultiplier(key: string): number
	const isRunning = Module:GetSecondsLeft("Server", key) > 0
		or Module:GetSecondsLeft("Global", key) > 0
	return if isRunning then multipliers[key] or 1 else 1
end

--[[
	When a boost ends after adding time to it, at most maximum from now.
]]
function Module.extend(current: number, now: number, seconds: number, maximum: number): number
	return math.min(math.max(current, now) + seconds, now + maximum)
end

local function refreshAsync()
	-- Errors when memory stores are down. What was known stays until then.
	const ok, saved = pcall(function()
		return MemoryStoreService:GetHashMap(MAP_NAME):GetAsync(MAP_KEY)
	end)
	if ok then
		endsAt.Global = saved or {}
		showOnClients()
	end
end

-- Changes when a global boost ends, everywhere. Returns false if it could not
-- be stored.
local function changeGlobalAsync(key: string, change: (current: number) -> number?): boolean
	const ok = pcall(function()
		endsAt.Global = MemoryStoreService:GetHashMap(MAP_NAME)
			:UpdateAsync(MAP_KEY, function(saved: any)
				const all = saved or {}
				all[key] = change(all[key] or 0)
				return all
			end, maxSeconds) or {}
	end)
	showOnClients()
	if ok then
		-- Other servers notice by themselves within a minute without this.
		pcall(function()
			MessagingService:PublishAsync(TOPIC, key)
		end)
	end
	return ok
end

--[[
	Starts a boost, or adds time to it while it runs. Returns false for an
	unknown boost or when a global one could not be stored. Yields.
]]
function Module:AddTimeAsync(scope: Scope, key: string, seconds: number): boolean
	if not multipliers[key] or not (seconds > 0 and seconds < math.huge) then
		return false
	end
	local function add(current: number): number
		return Module.extend(current, os.time(), seconds, maxSeconds)
	end
	if scope == "Global" then
		return changeGlobalAsync(key, add)
	end
	endsAt.Server[key] = add(endsAt.Server[key] or 0)
	showOnClients()
	return true
end

--[[
	Ends a boost now. Yields.
]]
function Module:StopAsync(scope: Scope, key: string): boolean
	if scope == "Global" then
		return changeGlobalAsync(key, function()
			return nil
		end)
	end
	endsAt.Server[key] = nil
	showOnClients()
	return true
end

function Module:Start()
	task.spawn(function()
		-- Errors when messaging is down; the refresh below still runs.
		pcall(function()
			MessagingService:SubscribeAsync(TOPIC, refreshAsync)
		end)
		while true do
			refreshAsync()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return Module
