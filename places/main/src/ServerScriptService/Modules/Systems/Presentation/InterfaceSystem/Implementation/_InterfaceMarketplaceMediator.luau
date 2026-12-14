--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const MarketplaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceClientService"
)
const MachineSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MachineSystem/SystemPackage/MachineSharedService"
)
const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)

const StealSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/StealSystem/SystemPackage/StealSharedService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")

-- What each product gave, when it isn't a potion, a cash bundle or a gift.
const PRODUCT_GAVE: { [string]: string } = {
	StarterPack = "Cash, 2x Luck and a Gold brainrot added",
	OfflineEarnings2x = "Your offline earnings were doubled",
}
for _, product in StealSharedService.Products do
	PRODUCT_GAVE[product] = "It's in your backpack"
end
-- Products whose own screen shows what came out.
const REVEALED: { [string]: boolean } = {
	[MachineSharedService.SpinProduct] = true,
	[MachineSharedService.CapsuleProduct] = true,
}
const PASS_GAVE = "Your perks are on now"
const DEFAULT_GAVE = "Thanks for supporting the game!"

local Module = {}

local function productGave(key: string): string
	const potion = MarketplaceConfig.Potions[key]
	if potion then
		const doses = math.max(potion.Seconds // MarketplaceConfig.PotionDoseSeconds, 1)
		const minutes = MarketplaceConfig.PotionDoseSeconds // 60
		return `+{doses} potion{if doses == 1 then "" else "s"} ({minutes} min) added`
	elseif MarketplaceConfig.CashBundles[key] then
		return "Cash added to your balance"
	elseif MarketplaceConfig.PassGifts[key] or MarketplaceConfig.ProductGifts[key] then
		return "Your gift is on its way!"
	end
	return PRODUCT_GAVE[key] or DEFAULT_GAVE
end

local function thankAsync(kind: "Pass" | "Product", key: string?)
	if key and (MarketplaceConfig.ManagerPacks[key] or REVEALED[key]) then
		-- A reveal shows what it gave.
		return
	end
	if not key then
		InterfaceClientService:ShowThanks({ ItemName = "Purchase", Gave = DEFAULT_GAVE })
		return
	end
	-- Usually known already: the windows load every price on join.
	const info = MarketplaceClientService:GetInfoAsync(kind, key)
	InterfaceClientService:ShowThanks({
		ItemName = if info then info.Name else key,
		Gave = if kind == "Pass" then PASS_GAVE else productGave(key),
		Icon = if info then info.Icon else nil,
	})
end

function Module:Init()
	MarketplaceClientService.GiftReceived:Connect(function(kind: string, key: string, giver: string)
		const packs = MarketplaceConfig.ManagerPacks[key]
		if packs then
			const what = if packs == 1 then "a Manager Pack" else `{packs} Manager Packs`
			InterfaceClientService:Notify("Info", `{giver} sent you {what}!`)
			return
		end
		const info = MarketplaceClientService:GetInfoAsync(kind :: "Pass" | "Product", key)
		InterfaceClientService:ShowThanks({
			ItemName = if info then info.Name else key,
			Gave = if kind == "Pass" then PASS_GAVE else productGave(key),
			Icon = if info then info.Icon else nil,
			From = giver,
		})
	end)
end

function Module:Start()
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, isPurchased: boolean)
			if isPurchased and userId == Players.LocalPlayer.UserId then
				thankAsync("Product", MarketplaceClientService:GetProductKey(productId))
			end
		end
	)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, isPurchased: boolean)
			if isPurchased and player == Players.LocalPlayer then
				thankAsync("Pass", MarketplaceClientService:GetPassKey(passId))
			end
		end
	)
end

return Module
