--!strict

const BoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostServerService"
)
const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)
const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)
const TitleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleServerService"
)

const CashServerService = require("../SystemPackage/CashServerService")

const CashConfig = require("./CashConfig")

local Module = {}

function Module:Init()
	CashServerService:RegisterTemporaryMultiplier("CashBoost", function(player)
		return BoostServerService:GetMultiplier(player, "Cash")
	end)
	CashServerService:RegisterMultiplier("DoubleCashPass", function(player)
		return if MarketplaceServerService:OwnsPass(player, "DoubleCash")
			then CashConfig.DoubleCashMultiplier
			else 1
	end)
	CashServerService:RegisterMultiplier("VipPass", function(player)
		return if MarketplaceServerService:OwnsPass(player, "VIP")
			then MarketplaceConfig.VipCashMultiplier
			else 1
	end)
	CashServerService:RegisterMultiplier("Title", function(player)
		return TitleServerService:GetCashMultiplier(player)
	end)
end

return Module
