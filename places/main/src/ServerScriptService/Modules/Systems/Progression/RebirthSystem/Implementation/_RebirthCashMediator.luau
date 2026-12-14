--!strict

const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)

const RebirthServerService = require("../SystemPackage/RebirthServerService")

local Module = {}

function Module:Init()
	RebirthServerService:RegisterRequirement("Cash", function(player: Player, cost: number): boolean
		return CashServerService:GetCash(player) >= cost
	end)
	-- A rebirth wipes all cash, so paying is setting it to the starter cash.
	RebirthServerService:RegisterPayment("Cash", function(player: Player)
		CashServerService:SetCash(player, RebirthServerService:GetSettings().StarterCash)
		CashServerService:ResetBestIncome(player)
	end)
end

return Module
