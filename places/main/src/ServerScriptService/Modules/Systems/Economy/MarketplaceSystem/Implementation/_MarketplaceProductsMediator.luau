--!strict

const BoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostServerService"
)
const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)
const OfflineEarningsServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/OfflineEarningsSystem/SystemPackage/OfflineEarningsServerService"
)
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)

const MarketplaceServerService = require("../SystemPackage/MarketplaceServerService")

const MarketplaceConfig = require("./MarketplaceConfig")
const cashBundleAmount = require("./cashBundleAmount")

const OFFLINE_EARNINGS_MULTIPLIER = 2

local Module = {}

function Module:Init()
	for bundleKey, passKeys in MarketplaceConfig.Bundles do
		MarketplaceServerService:RegisterPassBundle(bundleKey, passKeys)
	end
	for giftKey, passKey in MarketplaceConfig.PassGifts do
		MarketplaceServerService:RegisterGift(giftKey, { PassKey = passKey })
	end
	for giftKey, productKey in MarketplaceConfig.ProductGifts do
		MarketplaceServerService:RegisterGift(giftKey, { ProductKey = productKey })
	end
	for productKey, count in MarketplaceConfig.ManagerPacks do
		MarketplaceServerService:RegisterProductHandler(
			productKey,
			function(player: Player): boolean
				return ManagerServerService:OpenPacks(player, count)
			end
		)
	end

	for passKey, rewards in MarketplaceConfig.PassRewards do
		MarketplaceServerService:RegisterPassReward(passKey, function(player: Player): boolean
			return RewardServerService:GrantAll(player, rewards)
		end)
	end

	-- Bought potions are stored as doses, keyed by boost; the player uses
	-- them from the Shop.
	const doseSeconds = MarketplaceConfig.PotionDoseSeconds
	for productKey, potion in MarketplaceConfig.Potions do
		BoostServerService:RegisterPotion(potion.Boost, potion.Boost, doseSeconds)
		MarketplaceServerService:RegisterProductHandler(
			productKey,
			function(player: Player): boolean
				return BoostServerService:AddPotion(
					player,
					potion.Boost,
					math.max(potion.Seconds // doseSeconds, 1)
				)
			end
		)
	end

	for productKey, bundle in MarketplaceConfig.CashBundles do
		MarketplaceServerService:RegisterProductHandler(
			productKey,
			function(player: Player): boolean
				const data = DataServerService:GetData(player)
				return data ~= nil
					and CashServerService:AddCash(
						player,
						cashBundleAmount(
							bundle,
							CashServerService:GetBestIncome(player),
							data.Rebirths(),
							MarketplaceConfig.CashMinimumGrowth
						)
					)
			end
		)
	end

	MarketplaceServerService:RegisterProductHandler("StarterPack", function(player: Player): boolean
		const data = DataServerService:GetData(player)
		if not data or not RewardServerService:GrantAll(player, MarketplaceConfig.StarterPack) then
			return false
		end
		data.StarterPackBought(true)
		return true
	end)

	MarketplaceServerService:RegisterProductHandler(
		"OfflineEarnings2x",
		function(player: Player): boolean
			return OfflineEarningsServerService:Collect(player, OFFLINE_EARNINGS_MULTIPLIER)
		end
	)
end

return Module
