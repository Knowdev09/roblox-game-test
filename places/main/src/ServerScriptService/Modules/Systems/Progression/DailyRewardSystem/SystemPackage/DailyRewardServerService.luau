--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const DailyRewardSharedService = require("./DailyRewardSharedService")

const CLAIM_COOLDOWN = 1

local Module = setmetatable({}, DailyRewardSharedService)

local multiplierOf = function(_player: Player): number
	return 1
end

--[[
	Sets how many times over a player gets each reward, 1 by default.
]]
function Module:SetMultiplier(getMultiplier: (player: Player) -> number)
	multiplierOf = getMultiplier
end

--[[
	Client request: claim today's reward. Returns the day claimed, or nil.
]]
function Module:RequestClaim(player: Player): number?
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "ClaimDaily", CLAIM_COOLDOWN) then
		return nil
	end

	const rules = Module:GetSettings()
	const state = Module.getClaimState(
		data.DailyReward.Claimed(),
		data.DailyReward.LastClaim(),
		os.time(),
		rules
	)
	if not state.CanClaim then
		return nil
	end
	const reward = table.clone(rules.Rewards[state.NextDay])
	reward.Amount *= multiplierOf(player)
	if not RewardServerService:Grant(player, reward) then
		return nil
	end
	data.DailyReward.Claimed(state.Claimed + 1)
	data.DailyReward.LastClaim(os.time())
	return state.NextDay
end

function Module:Init()
	Networker.server.new("DailyReward", Module :: any, { Module.RequestClaim } :: any)
end

return Module
