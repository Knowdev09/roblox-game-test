--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const CLAIM_COOLDOWN = 0.25

--[[
	The reward for discovering an entry, or nil for an unknown entry.
]]
export type RewardResolver = (entryKey: string) -> RewardTypes.Reward?

local Module = {}

-- Fires with the player and the entry key the first time they discover it.
Module.Discovered = Signal.new()

local resolveReward: RewardResolver = function(_entryKey)
	return nil
end

function Module:SetRewardResolver(resolver: RewardResolver)
	resolveReward = resolver
end

--[[
	Marks an entry (a brainrot and mutation) as discovered. Returns whether it
	was new.
]]
function Module:Discover(player: Player, entryKey: string): boolean
	const data = DataServerService:GetData(player)
	if not data or data.Index.Discovered()[entryKey] then
		return false
	end
	data.Index.Discovered[entryKey](true)
	Module.Discovered:Fire(player, entryKey)
	return true
end

local function claim(player: Player, entryKey: string): boolean
	const data = DataServerService:GetData(player)
	if not data or not data.Index.Discovered()[entryKey] or data.Index.Claimed()[entryKey] then
		return false
	end
	const reward = resolveReward(entryKey)
	if not reward or not RewardServerService:Grant(player, reward) then
		return false
	end
	data.Index.Claimed[entryKey](true)
	return true
end

--[[
	Client request: claim the reward of one discovered entry.
]]
function Module:RequestClaim(player: Player, entryKey: unknown): boolean
	if
		typeof(entryKey) ~= "string" or not RateLimit.allow(player, "ClaimIndex", CLAIM_COOLDOWN)
	then
		return false
	end
	return claim(player, entryKey)
end

--[[
	Client request: claim every discovered entry's reward. Returns how many.
]]
function Module:RequestClaimAll(player: Player): number
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "ClaimIndex", CLAIM_COOLDOWN) then
		return 0
	end
	local count = 0
	for entryKey in data.Index.Discovered() do
		if claim(player, entryKey) then
			count += 1
		end
	end
	return count
end

function Module:Init()
	Networker.server.new(
		"Index",
		Module :: any,
		{ Module.RequestClaim :: any, Module.RequestClaimAll }
	)
end

return Module
