--!strict

const MarketplaceSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceSharedService"
)

const ChatTagClientService = require("../SystemPackage/ChatTagClientService")

const VIP_COLOR = Color3.fromRGB(255, 200, 40)

local Module = {}

function Module:Init()
	ChatTagClientService:RegisterTag({
		Text = "VIP",
		Color = VIP_COLOR,
		Attribute = MarketplaceSharedService.PASS_ATTRIBUTE_PREFIX .. "VIP",
	})
end

return Module
