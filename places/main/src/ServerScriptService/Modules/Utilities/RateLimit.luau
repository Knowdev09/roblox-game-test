--!strict

--[[
	Per-player cooldowns for remote handlers: a request that comes sooner
	than the cooldown after the last allowed one is dropped.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

local Module = {}

const lastAllowed: { [Player]: { [string]: number } } = {}

--[[
	True if the player may run the action now, and starts its cooldown.
]]
function Module.allow(player: Player, action: string, cooldownSeconds: number): boolean
	local times = lastAllowed[player]
	if not times then
		times = {}
		lastAllowed[player] = times
	end

	const now = os.clock()
	const last = times[action]
	if last and now - last < cooldownSeconds then
		return false
	end
	times[action] = now
	return true
end

if RunService:IsRunning() then
	Players.PlayerRemoving:Connect(function(player: Player)
		lastAllowed[player] = nil
	end)
end

return Module
