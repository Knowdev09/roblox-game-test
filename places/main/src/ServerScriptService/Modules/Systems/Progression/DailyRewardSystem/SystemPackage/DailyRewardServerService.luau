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
	if
		not state.CanClaim or not RewardServerService:Grant(player, rules.Rewards[state.NextDay])
	then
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
