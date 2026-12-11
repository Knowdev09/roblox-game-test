--!strict

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

-- Roblox allows few writes per key; once a minute per player keeps well under.
const UPDATE_SECONDS = 60
const TOP_COUNT = 10
const STORE_PREFIX = "Leaderboard_"
-- Networker key the boards replicate under (see LeaderboardClientService).
const BOARDS_KEY = "Boards"

export type Entry = {
	UserId: number,
	Value: number,
}
export type StatGetter = (player: Player) -> number?

local Module = {}

const stats: { [string]: StatGetter } = {}
local boards: { [string]: { Entry } } = {}
local network: Networker.Server

local function updateStat(statKey: string, getter: StatGetter)
	const store = DataStoreService:GetOrderedDataStore(STORE_PREFIX .. statKey)
	for _, player in Players:GetPlayers() do
		const value = getter(player)
		if value then
			-- Writes fail when DataStores are down or not enabled in Studio.
			pcall(function()
				store:SetAsync(tostring(player.UserId), math.floor(value))
			end)
		end
	end

	const ok, pages = pcall(function()
		return store:GetSortedAsync(false, TOP_COUNT)
	end)
	if not ok then
		return
	end
	const entries = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		table.insert(entries, {
			UserId = tonumber(item.key) or 0,
			Value = item.value,
		})
	end
	boards[statKey] = entries
end

local function updateAll()
	const nextBoards = table.clone(boards)
	for statKey, getter in stats do
		updateStat(statKey, getter)
		nextBoards[statKey] = boards[statKey]
	end
	boards = nextBoards
	network:setAll(BOARDS_KEY, boards)
end

--[[
	Adds a leaderboard ranking every player by the getter's value.
]]
function Module:RegisterStat(statKey: string, getter: StatGetter)
	stats[statKey] = getter
end

--[[
	The top players of a stat, best first, as last fetched.
]]
function Module:GetTop(statKey: string): { Entry }
	return boards[statKey] or {}
end

function Module:Init()
	network = Networker.server.new("Leaderboard", Module :: any)
end

function Module:Start()
	Players.PlayerAdded:Connect(function(player: Player)
		network:set(player, BOARDS_KEY, boards)
	end)
	task.spawn(function()
		while true do
			updateAll()
			task.wait(UPDATE_SECONDS)
		end
	end)
end

return Module
