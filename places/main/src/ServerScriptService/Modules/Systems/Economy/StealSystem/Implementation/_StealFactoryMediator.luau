--!strict

--[[
	The prompt on another player's brainrot: its Robux price, or why it can't
	be stolen. Pressing it opens the purchase.
]]

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const MarketplaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceClientService"
)

const StealClientService = require("../SystemPackage/StealClientService")

-- Roblox fonts draw this private-use character as the Robux symbol.
const ROBUX = utf8.char(0xE002)

local Module = {}

-- Robux price of each product, once known.
const prices: { [string]: number } = {}

local function getText(data: any, plotId: number, key: string): string?
	const root = ReplicatedStorage:FindFirstChild(FactoryClientService.StateFolderName)
	const state = if root then root:FindFirstChild(tostring(plotId)) else nil
	const ownerRebirths = if state then state:GetAttribute("Rebirths") :: number? else nil
	if not ownerRebirths then
		return nil
	elseif
		not StealClientService.canReach(
			ownerRebirths,
			data.Rebirths(),
			MarketplaceClientService:OwnsPass("Steal")
		)
	then
		return "Rebirth too low"
	end
	const product = StealClientService.getProduct(
		BrainrotCatalog.worth(key) or 0,
		StealClientService.getBestOwnWorth(data.Factory.Floors())
	)
	const price = prices[product]
	return if price then `Steal {ROBUX}{price}` else "Steal"
end

local function stealAsync(plotId: number, itemId: number)
	const problem, product = StealClientService:RequestAsync(plotId, itemId)
	if product then
		MarketplaceClientService:PromptProduct(product)
	else
		FactoryClientService.Noticed:Fire("Error", problem or "Try again")
	end
end

function Module:Start()
	FactoryClientService.StealRequested:Connect(stealAsync)
	StealClientService.Robbed:Connect(function(thief: string, key: string)
		const entry = BrainrotCatalog.getEntry(key)
		FactoryClientService.Noticed:Fire(
			"Error",
			`{thief} stole your {if entry then entry.Name else "brainrot"}!`
		)
	end)
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		FactoryClientService:SetStealText(function(plotId: number, key: string): string?
			return getText(data, plotId, key)
		end)
		for _, product in StealClientService.Products do
			prices[product] = MarketplaceClientService:GetPriceAsync("Product", product) :: any
		end
	end)
end

return Module
