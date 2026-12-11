--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const GroupRewardSharedService = require("./GroupRewardSharedService")

-- IsInGroupAsync is a web call, so claims are spaced out.
const CLAIM_COOLDOWN = 3

type ClaimResult = GroupRewardSharedService.ClaimResult

local Module = setmetatable({}, GroupRewardSharedService)

--[[
	Client request: claim the group reward once, if the player is in the group.
]]
function Module:RequestClaim(player: Player): ClaimResult
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "ClaimGroup", CLAIM_COOLDOWN) then
		return "TryAgain"
	end
	if data.GroupRewardClaimed() then
		return "AlreadyClaimed"
	end

	const rules = Module:GetSettings()
	if rules.GroupId == 0 then
		return "NotInGroup"
	end
	-- IsInGroupAsync fails when Roblox's web API is down.
	const ok, isInGroup = pcall(function()
		return player:IsInGroupAsync(rules.GroupId)
	end)
	if not ok then
		return "TryAgain"
	end
	if not isInGroup then
		return "NotInGroup"
	end

	data.GroupRewardClaimed(true)
	RewardServerService:GrantAll(player, rules.Rewards)
	return "Claimed"
end

function Module:Init()
	Networker.server.new("GroupReward", Module :: any, { Module.RequestClaim } :: any)
end

return Module
