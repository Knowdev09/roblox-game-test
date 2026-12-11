--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)

export type Multiplier = (player: Player) -> number
export type IncomeProvider = (player: Player) -> number

local Module = {}

const multipliers: { [string]: Multiplier } = {}
-- Production supplies the real income once it exists.
local incomeProvider: IncomeProvider = function(_player)
	return 0
end

local function isValidAmount(amount: number): boolean
	-- amount ~= amount catches NaN, which passes every range check.
	return amount == amount and amount >= 0 and amount < math.huge
end

function Module:GetCash(player: Player): number
	const data = DataServerService:GetData(player)
	return if data then data.Coins() else 0
end

--[[
	Adds cash as is: rewards, refunds and purchases, which no boost raises.
	Returns false if the player's data is not loaded.
]]
function Module:AddCash(player: Player, amount: number): boolean
	const data = DataServerService:GetData(player)
	if not data or not isValidAmount(amount) then
		return false
	end
	const whole = math.floor(amount)
	data.Coins(function(coins: number)
		return coins + whole
	end)
	data.TotalEarned(function(total: number)
		return total + whole
	end)
	return true
end

--[[
	Adds cash the player earned by playing, raised by every multiplier.
	Returns the amount added (0 if the data is not loaded).
]]
function Module:AddEarnings(player: Player, baseAmount: number): number
	const amount = math.floor(baseAmount * Module:GetMultiplier(player))
	return if Module:AddCash(player, amount) then amount else 0
end

--[[
	Takes cash if the player has enough. Returns whether it was taken.
]]
function Module:SpendCash(player: Player, amount: number): boolean
	const data = DataServerService:GetData(player)
	if not data or not isValidAmount(amount) or data.Coins() < amount then
		return false
	end
	data.Coins(function(coins: number)
		return coins - math.ceil(amount)
	end)
	return true
end

--[[
	Sets the player's cash outright, as a rebirth does. TotalEarned is kept.
]]
function Module:SetCash(player: Player, amount: number): boolean
	const data = DataServerService:GetData(player)
	if not data or not isValidAmount(amount) then
		return false
	end
	data.Coins(math.floor(amount))
	return true
end

--[[
	Adds a source of earnings multipliers (a pass, a boost, a title). All
	registered multipliers multiply together.
]]
function Module:RegisterMultiplier(name: string, multiplier: Multiplier)
	multipliers[name] = multiplier
end

function Module:GetMultiplier(player: Player): number
	local total = 1
	for _, multiplier in multipliers do
		total *= multiplier(player)
	end
	return total
end

--[[
	Sets where the player's base income per second comes from.
]]
function Module:SetIncomeProvider(provider: IncomeProvider)
	incomeProvider = provider
end

--[[
	What the player earns per second right now, multipliers included.
]]
function Module:GetIncomePerSecond(player: Player): number
	return incomeProvider(player) * Module:GetMultiplier(player)
end

return Module
