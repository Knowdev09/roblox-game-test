--!strict

const Players = game:GetService("Players")

const MarketplaceSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceSharedService"
)

export type Target = {
	UserId: number,
	Name: string,
	-- nil when they are not in this server.
	Player: Player?,
}

local Module = {}

--[[
	The user a payload names, by UserId or by exact Username, in this server or
	not. Returns nil and why when there is no such user. Yields.
]]
function Module.findAsync(payload: { [any]: unknown }): (Target?, string?)
	local userId = payload.UserId
	if typeof(payload.Username) == "string" then
		const username = MarketplaceSharedService.normalizeUsername(payload.Username)
		if not username then
			return nil, "No such username"
		end
		-- Errors for a username nobody has, and when Roblox's web API is down.
		const isFound, result = pcall(function(): any
			return Players:GetUserIdFromNameAsync(username)
		end)
		userId = if isFound then result else nil
	end
	if typeof(userId) ~= "number" or userId ~= userId or userId % 1 ~= 0 then
		return nil, "No such player"
	end

	const player = Players:GetPlayerByUserId(userId)
	if player then
		return { UserId = userId, Name = player.Name, Player = player }, nil
	end
	-- Errors for an id nobody has, and when Roblox's web API is down.
	const isFound, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if not isFound then
		return nil, "No such player"
	end
	return { UserId = userId, Name = name, Player = nil }, nil
end

return Module
