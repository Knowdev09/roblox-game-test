--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const MarketplaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceClientService"
)
const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")

const PASS_NAMES: { [string]: string } = {
	VIP = "VIP",
	DoubleCash = "2x Cash",
	DoubleLuck = "2x Luck",
	Masters = "Masters",
	Steal = "Steal",
}
const POTION_MESSAGE = "Your potion is in the Shop. Press Use when you want it!"
const DEFAULT_MESSAGE = "Thanks for supporting the game. Enjoy!"

local Module = {}

local function onProductPurchased(productId: number)
	const key = MarketplaceClientService:GetProductKey(productId)
	if key and MarketplaceConfig.Potions[key] then
		InterfaceClientService:ShowThanks(POTION_MESSAGE)
	elseif key and MarketplaceConfig.PassGifts[key] then
		InterfaceClientService:ShowThanks("Your gift is on its way!")
	else
		InterfaceClientService:ShowThanks(DEFAULT_MESSAGE)
	end
end

function Module:Start()
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, isPurchased: boolean)
			if isPurchased and userId == Players.LocalPlayer.UserId then
				onProductPurchased(productId)
			end
		end
	)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, isPurchased: boolean)
			if not isPurchased or player ~= Players.LocalPlayer then
				return
			end
			const key = MarketplaceClientService:GetPassKey(passId)
			const name = if key then PASS_NAMES[key] else nil
			InterfaceClientService:ShowThanks(
				if name then `{name} is yours. Enjoy!` else DEFAULT_MESSAGE
			)
		end
	)
end

return Module
