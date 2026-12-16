--!strict

const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const StealClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/StealSystem/SystemPackage/StealClientService"
)

const SoundClientService = require("../SystemPackage/SoundClientService")

const CASH_COOLDOWN = 1
-- The factory's sales play a quiet cue, and not every one of them. Cash worth
-- this many seconds of income came from something else.
const SALE_COOLDOWN = 3
const SALE_INCOME_SECONDS = 20
-- The same factory cue this soon again stays quiet.
const FACTORY_CUE_COOLDOWN = 0.15

-- What the player did in their factory, and the cue it plays.
const PROGRESS_CUES: { [string]: string } = {
	TakePart = "PickUp",
	TakeFinished = "PickUp",
	TakeItem = "PickUp",
	DropPart = "Drop",
	Place = "Drop",
	Craft = "Craft",
	Ship = "Ship",
	PutOnBelt = "Ship",
	Upgrade = "Buy",
	Staff = "Buy",
	Slots = "Buy",
	BuyFloor = "Unlock",
	Built = "Unlock",
}
-- Moments the factory draws; a sale already rings through the cash.
const SCENE_CUES: { [string]: string } = {
	PartDone = "PartDone",
	Combine = "Combine",
	Land = "Land",
}

local Module = {}

const lastPlayed: { [string]: number } = {}

local function playFactoryCue(cue: string)
	const now = os.clock()
	if now - (lastPlayed[cue] or 0) >= FACTORY_CUE_COOLDOWN then
		lastPlayed[cue] = now
		SoundClientService:Play(cue)
	end
end

local function onPurchaseFinished(isPurchased: boolean)
	if isPurchased then
		SoundClientService:Play("Purchase")
	end
end

function Module:Start()
	FactoryClientService.Progressed:Connect(function(action: string)
		const cue = PROGRESS_CUES[action]
		if cue then
			playFactoryCue(cue)
		end
	end)
	FactoryClientService.Cued:Connect(function(name: string, _position: Vector3, isHeard: boolean)
		const cue = SCENE_CUES[name] or if string.find(name, "^Reveal/") then "Unlock" else nil
		if cue and isHeard then
			playFactoryCue(cue)
		end
	end)
	StealClientService.Robbed:Connect(function()
		SoundClientService:Play("Steal")
	end)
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
