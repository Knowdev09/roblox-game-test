--!strict

const BoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostServerService"
)
const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)

const RewardServerService = require("../SystemPackage/RewardServerService")

local Module = {}

function Module:Init()
	RewardServerService:RegisterGranter("Cash", function(player, reward)
		return CashServerService:AddCash(player, reward.Amount)
	end)
	-- A boost reward's Amount is its length in seconds.
	RewardServerService:RegisterGranter("Boost", function(player, reward)
		return reward.Key ~= nil and BoostServerService:AddBoost(player, reward.Key, reward.Amount)
	end)
end

return Module
