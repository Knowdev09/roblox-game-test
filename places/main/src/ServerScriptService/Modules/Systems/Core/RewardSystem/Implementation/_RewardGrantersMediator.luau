--!strict

const BoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostServerService"
)
const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)
const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)

const RewardServerService = require("../SystemPackage/RewardServerService")
const RewardTypes = require("../SystemPackage/RewardTypes")

local Module = {}

function Module:Init()
	RewardServerService:RegisterGranter("Cash", function(player, reward)
		return CashServerService:AddCash(player, reward.Amount)
	end)
	-- Amount is seconds of the player's best income, so the reward keeps up
	-- with their progress.
	RewardServerService:RegisterGranter("IncomeCash", function(player, reward)
		const income = CashServerService:GetBestIncome(player)
		return CashServerService:AddCash(
			player,
			math.max(
				reward.Minimum or RewardTypes.IncomeCashMinimum,
				math.floor(income * reward.Amount)
			)
		)
	end)
	-- A boost reward's Amount is its length in seconds.
	RewardServerService:RegisterGranter("Boost", function(player, reward)
		return reward.Key ~= nil and BoostServerService:AddBoost(player, reward.Key, reward.Amount)
	end)
	RewardServerService:RegisterGranter("Manager", function(player, reward)
		return reward.Key ~= nil and ManagerServerService:Grant(player, reward.Key, reward.Amount)
	end)
	-- Key is the entry key of a brainrot.
	RewardServerService:RegisterGranter("Brainrot", function(player, reward)
		return reward.Key ~= nil and InventoryServerService:Add(player, reward.Key, reward.Amount)
	end)
	RewardServerService:RegisterGranter("ManagerPack", function(player, reward)
		return ManagerServerService:OpenPacks(player, reward.Amount)
	end)
end

return Module
