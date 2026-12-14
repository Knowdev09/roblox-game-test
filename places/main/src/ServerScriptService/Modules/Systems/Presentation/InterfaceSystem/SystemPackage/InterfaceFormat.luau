--!strict

const SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local Module = {}

--[[
	Short cash text: 950 is "$950", 15240 is "$15.2K", 150000 is "$150K".
	Rounds down, so the shown amount is never more than the player has.
]]
function Module.formatCash(amount: number): string
	if amount < 1000 then
		return `${math.floor(amount)}`
	end
	local tier = math.min(math.floor(math.log10(amount) / 3), #SUFFIXES)
	local shortened = amount / 1000 ^ tier
	-- log10 can land just under a whole power, so 1e6 would read "1000K".
	if shortened >= 1000 and tier < #SUFFIXES then
		tier += 1
		shortened /= 1000
	end
	if shortened >= 100 then
		return `${math.floor(shortened)}{SUFFIXES[tier]}`
	end
	const tenths = math.floor(shortened * 10)
	const text = if tenths % 10 == 0
		then tostring(tenths // 10)
		else string.format("%.1f", tenths / 10)
	return `${text}{SUFFIXES[tier]}`
end

--[[
	What something sells for, or "$--" while that is undecided.
]]
function Module.formatWorth(worth: number?): string
	return if worth then Module.formatCash(worth) else "$--"
end

--[[
	Income per second, such as "+$120/s".
]]
function Module.formatIncome(amountPerSecond: number): string
	return `+{Module.formatCash(amountPerSecond)}/s`
end

return Module
