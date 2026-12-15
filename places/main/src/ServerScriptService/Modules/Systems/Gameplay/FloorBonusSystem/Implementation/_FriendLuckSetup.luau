--!strict

--[[
	Friends playing in the same server raise each other's luck.
]]

const Players = game:GetService("Players")

const FloorBonusServerService = require("../SystemPackage/FloorBonusServerService")

-- PLACEHOLDER: see the vault's Config To Ask note.
const LUCK_PER_FRIEND = 0.1
const MAX_FRIENDS = 5

local Module = {}

-- Friends of each player who are in this server.
const friendCounts: { [Player]: number } = {}

local function countFriendsAsync(player: Player): number
	local count = 0
	for _, other in Players:GetPlayers() do
		-- IsFriendsWithAsync is a web call and fails when Roblox's API is down.
		const ok, isFriend = pcall(function()
			return other ~= player and player:IsFriendsWithAsync(other.UserId)
		end)
		if ok and isFriend then
			count += 1
		end
	end
	return count
end

local function recountAll()
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			const count = countFriendsAsync(player)
			if player.Parent then
				friendCounts[player] = count
			end
		end)
	end
end

function Module:Init()
	FloorBonusServerService:RegisterBonus("Luck", "Friends", function(player: Player): number
		return 1 + math.min(friendCounts[player] or 0, MAX_FRIENDS) * LUCK_PER_FRIEND
	end)
	Players.PlayerAdded:Connect(recountAll)
	Players.PlayerRemoving:Connect(function(player: Player)
		friendCounts[player] = nil
		task.defer(recountAll)
	end)
	recountAll()
end

return Module
