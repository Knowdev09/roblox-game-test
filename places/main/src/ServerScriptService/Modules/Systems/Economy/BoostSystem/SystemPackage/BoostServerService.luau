--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const TICK_SECONDS = 1
const USE_POTION_COOLDOWN = 0.5

local Module = {}

-- Multiplier each boost gives while it runs, by boost key.
const multipliers: { [string]: number } = {}
-- What each potion adds when used, by potion key.
const potions: { [string]: { Boost: string, Seconds: number } } = {}

local function tickBoosts(elapsed: number)
	for _, player in Players:GetPlayers() do
		const data = DataServerService:GetData(player)
		if not data then
			continue
		end
		for key, secondsLeft in data.Boosts() do
			const remaining = secondsLeft - elapsed
			data.Boosts[key](if remaining > 0 then remaining else nil)
		end
	end
end

--[[
	Adds a kind of boost and what it multiplies by while it runs.
]]
function Module:RegisterBoost(key: string, multiplier: number)
	multipliers[key] = multiplier
end

--[[
	Adds time to one of the player's boosts. Time counts down only while the
	player is in the game. Returns false for an unknown boost or unloaded data.
]]
function Module:AddBoost(player: Player, key: string, seconds: number): boolean
	const data = DataServerService:GetData(player)
	if not data or not multipliers[key] or not (seconds > 0 and seconds < math.huge) then
		return false
	end
	data.Boosts[key](function(secondsLeft: number?)
		return (secondsLeft or 0) + seconds
	end)
	return true
end

function Module:GetSecondsLeft(player: Player, key: string): number
	const data = DataServerService:GetData(player)
	return if data then data.Boosts()[key] or 0 else 0
end

--[[
	The boost's multiplier while it runs, else 1.
]]
function Module:GetMultiplier(player: Player, key: string): number
	return if Module:GetSecondsLeft(player, key) > 0 then multipliers[key] or 1 else 1
end

--[[
	Adds a potion the player can keep and use later for a boost's time.
]]
function Module:RegisterPotion(key: string, boost: string, seconds: number)
	potions[key] = { Boost = boost, Seconds = seconds }
end

--[[
	Stores potions for the player to use later. Returns false for an unknown
	potion or unloaded data.
]]
function Module:AddPotion(player: Player, key: string, amount: number): boolean
	const data = DataServerService:GetData(player)
	if not data or not potions[key] or not (amount >= 1 and amount < math.huge) then
		return false
	end
	data.Potions[key](function(count: number?)
		return (count or 0) + amount
	end)
	return true
end

--[[
	Client request: drinks one stored potion, adding its boost time.
]]
function Module:UsePotion(player: Player, key: unknown): boolean
	if typeof(key) ~= "string" or not RateLimit.allow(player, "UsePotion", USE_POTION_COOLDOWN) then
		return false
	end
	const potion = potions[key]
	const data = DataServerService:GetData(player)
	if not potion or not data then
		return false
	end
	const count = data.Potions()[key] or 0
	if count < 1 or not Module:AddBoost(player, potion.Boost, potion.Seconds) then
		return false
	end
	data.Potions[key](if count > 1 then count - 1 else nil)
	return true
end

function Module:Init()
	Networker.server.new("Boost", Module :: any, { Module.UsePotion } :: any)
end

function Module:Start()
	task.spawn(function()
		while true do
			tickBoosts(task.wait(TICK_SECONDS))
		end
	end)
end

return Module
