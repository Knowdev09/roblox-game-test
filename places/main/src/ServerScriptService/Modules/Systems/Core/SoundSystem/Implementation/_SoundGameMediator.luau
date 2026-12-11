--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const SoundClientService = require("../SystemPackage/SoundClientService")

-- shortcut: one cash cue at most this often; give factory sales their own
-- cue once income ticks every second, or this will chime nonstop.
const CASH_COOLDOWN = 1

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
			if newCoins > coins and os.clock() - lastCashCue >= CASH_COOLDOWN then
				lastCashCue = os.clock()
				SoundClientService:Play("Cash")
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
