--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)

const SoundClientService = require("../SystemPackage/SoundClientService")

const CASH_COOLDOWN = 1
-- The factory's sales play a quiet cue, and not every one of them. Cash worth
-- this many seconds of income came from something else.
const SALE_COOLDOWN = 3
const SALE_INCOME_SECONDS = 20

local Module = {}

local function onPurchaseFinished(isPurchased: boolean)
	if isPurchased then
		SoundClientService:Play("Purchase")
	end
end

function Module:Start()
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(_userId, _productId, isPurchased)
			onPurchaseFinished(isPurchased)
		end
	)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, _passId, isPurchased)
		if player == Players.LocalPlayer then
			onPurchaseFinished(isPurchased)
		end
	end)

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		local coins = data.Coins()
		local rebirths = data.Rebirths()
		local lastCashCue = 0
		data.Coins.Changed(function(newCoins: number)
			const factory = FactoryClientService:GetOwnState()
			const income = if factory then factory:GetAttribute("Income") :: number? or 0 else 0
			const isSale = newCoins - coins < income * SALE_INCOME_SECONDS
			const cooldown = if isSale then SALE_COOLDOWN else CASH_COOLDOWN
			if newCoins > coins and os.clock() - lastCashCue >= cooldown then
				lastCashCue = os.clock()
				SoundClientService:Play(if isSale then "Sale" else "Cash")
			end
			coins = newCoins
		end)
		data.Rebirths.Changed(function(newRebirths: number)
			if newRebirths > rebirths then
				SoundClientService:Play("Rebirth")
			end
			rebirths = newRebirths
		end)
	end)
end

return Module
