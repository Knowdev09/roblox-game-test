--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const CodesSharedService = require("./CodesSharedService")

const REDEEM_COOLDOWN = 1

export type Code = {
	Rewards: { RewardTypes.Reward },
	-- os.time after which the code stops working. nil never expires.
	ExpiresAt: number?,
}

type RedeemResult = CodesSharedService.RedeemResult

local Module = setmetatable({}, CodesSharedService)

local codes: { [string]: Code } = {}

--[[
	Sets the codes players can redeem, keyed by code in upper case.
]]
function Module:SetCodes(newCodes: { [string]: Code })
	codes = newCodes
end

--[[
	Client request: redeem a code once.
]]
function Module:RequestRedeem(player: Player, input: unknown): RedeemResult
	if typeof(input) ~= "string" then
		return "Invalid"
	end
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "RedeemCode", REDEEM_COOLDOWN) then
		return "TryAgain"
	end

	const code = Module.normalize(input)
	const entry = code and codes[code]
	if not code or not entry then
		return "Invalid"
	end
	if data.RedeemedCodes()[code] then
		return "AlreadyRedeemed"
	end
	if entry.ExpiresAt and os.time() > entry.ExpiresAt then
		return "Expired"
	end

	data.RedeemedCodes[code](true)
	RewardServerService:GrantAll(player, entry.Rewards)
	return "Redeemed"
end

function Module:Init()
	Networker.server.new("Codes", Module :: any, { Module.RequestRedeem } :: any)
end

return Module
