--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const OfflineEarningsSharedService = require("./OfflineEarningsSharedService")

-- How often the last-seen time is saved, so a server crash loses little.
const SAVE_SECONDS = 30
const COLLECT_COOLDOWN = 1

export type IncomeProvider = (player: Player) -> number
export type Granter = (player: Player, amount: number) -> boolean

local Module = setmetatable({}, OfflineEarningsSharedService)

local incomeProvider: IncomeProvider = function(_player)
	return 0
end
local granter: Granter = function(_player, _amount)
	return false
end

local function markSeen(player: Player)
	const data = DataServerService:GetData(player)
	if not data then
		return
	end
	data.OfflineEarnings.LastSeen(os.time())
	data.OfflineEarnings.LastIncomePerSecond(incomeProvider(player))
end

local function onPlayerAddedAsync(player: Player)
	const data = DataServerService:WaitForDataAsync(player)
	if not data then
		return
	end
	const offline = data.OfflineEarnings
	const lastSeen = offline.LastSeen()
	if lastSeen > 0 then
		const awaySeconds = os.time() - lastSeen
		const earned =
			Module.calculate(awaySeconds, offline.LastIncomePerSecond(), Module:GetSettings())
		if earned > 0 then
			offline.Pending(function(pending: number)
				return pending + earned
			end)
			offline.AwaySeconds(awaySeconds)
		end
	end
	markSeen(player)
end

--[[
	Sets where the player's income per second comes from.
]]
function Module:SetIncomeProvider(provider: IncomeProvider)
	incomeProvider = provider
end

--[[
	Sets how collected earnings are given (as cash).
]]
function Module:SetGranter(newGranter: Granter)
	granter = newGranter
end

--[[
	Gives the player their waiting offline earnings times multiplier.
	Returns false when there is nothing to collect or it was not given.
]]
function Module:Collect(player: Player, multiplier: number): boolean
	const data = DataServerService:GetData(player)
	if not data then
		return false
	end
	const pending = data.OfflineEarnings.Pending()
	if pending <= 0 or not granter(player, pending * multiplier) then
		return false
	end
	data.OfflineEarnings.Pending(0)
	data.OfflineEarnings.AwaySeconds(0)
	return true
end

--[[
	Client request: collect the offline earnings at the normal rate.
]]
function Module:RequestCollect(player: Player): boolean
	if not RateLimit.allow(player, "CollectOffline", COLLECT_COOLDOWN) then
		return false
	end
	return Module:Collect(player, 1)
end

function Module:Init()
	Networker.server.new("OfflineEarnings", Module :: any, { Module.RequestCollect } :: any)
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAddedAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAddedAsync, player)
	end
	Players.PlayerRemoving:Connect(markSeen)

	task.spawn(function()
		while true do
			task.wait(SAVE_SECONDS)
			for _, player in Players:GetPlayers() do
				markSeen(player)
			end
		end
	end)
end

return Module
