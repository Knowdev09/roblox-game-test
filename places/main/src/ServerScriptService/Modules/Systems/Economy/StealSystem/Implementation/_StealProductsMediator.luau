--!strict

const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)

const StealServerService = require("../SystemPackage/StealServerService")

local Module = {}

function Module:Init()
	StealServerService:SetPassCheck(function(player: Player): boolean
		return MarketplaceServerService:OwnsPass(player, "Steal")
	end)
	for _, product in StealServerService.Products do
		MarketplaceServerService:RegisterProductHandler(product, function(player: Player): boolean
			return StealServerService:Grant(player, product)
		end)
	end
end

return Module
