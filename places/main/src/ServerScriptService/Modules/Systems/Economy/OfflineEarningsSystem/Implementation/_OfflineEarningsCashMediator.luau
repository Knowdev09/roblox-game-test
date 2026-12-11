--!strict

const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)

const OfflineEarningsServerService = require("../SystemPackage/OfflineEarningsServerService")

local Module = {}

function Module:Init()
	OfflineEarningsServerService:SetIncomeProvider(function(player: Player): number
		return CashServerService:GetIncomePerSecond(player)
	end)
	OfflineEarningsServerService:SetGranter(function(player: Player, amount: number): boolean
		return CashServerService:AddCash(player, amount)
	end)
end

return Module
