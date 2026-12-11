--!strict

const Players = game:GetService("Players")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)

const TICK_SECONDS = 1

local Module = {}

-- Multiplier each boost gives while it runs, by boost key.
const multipliers: { [string]: number } = {}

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

function Module:Start()
	task.spawn(function()
		while true do
			tickBoosts(task.wait(TICK_SECONDS))
		end
	end)
end

return Module
