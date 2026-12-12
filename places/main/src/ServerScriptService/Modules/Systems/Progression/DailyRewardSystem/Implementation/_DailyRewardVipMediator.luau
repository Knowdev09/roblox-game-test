--!strict

const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)
const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)

const DailyRewardServerService = require("../SystemPackage/DailyRewardServerService")

local Module = {}

function Module:Init()
	DailyRewardServerService:SetMultiplier(function(player: Player): number
		return if MarketplaceServerService:OwnsPass(player, "VIP")
			then MarketplaceConfig.VipDailyRewardMultiplier
			else 1
	end)
end

return Module
