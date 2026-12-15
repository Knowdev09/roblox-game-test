--!strict

--[[
	What raises a floor's production: Speed (how fast it makes brainrots),
	Luck (its mutation chances) and Value (what its brainrots sell for).

	Every source (a manager, an upgrade, a potion, a pass) registers one
	multiplier per kind under its own name, and all of them multiply. The same
	name twice replaces the first, so no source can count double.

	Value is only for what belongs to one floor. Boosts on all of the player's
	earnings are CashServerService's, applied when the cash is added: never
	register one in both.
]]

export type Kind = "Speed" | "Luck" | "Value"
export type Bonus = (player: Player, floor: number) -> number

local Module = {}

const bonuses: { [Kind]: { [string]: Bonus } } = { Speed = {}, Luck = {}, Value = {} }

function Module:RegisterBonus(kind: Kind, name: string, bonus: Bonus)
	bonuses[kind][name] = bonus
end

--[[
	Every bonus of a kind on one floor, multiplied together.
]]
function Module:GetMultiplier(player: Player, floor: number, kind: Kind): number
	local total = 1
	for _, bonus in bonuses[kind] do
		total *= bonus(player, floor)
	end
	return total
end

--[[
	Each bonus of a kind on one floor by its name, leaving out those that
	change nothing.
]]
function Module:GetBreakdown(player: Player, floor: number, kind: Kind): { [string]: number }
	const breakdown = {}
	for name, bonus in bonuses[kind] do
		const multiplier = bonus(player, floor)
		if multiplier ~= 1 then
			breakdown[name] = multiplier
		end
	end
	return breakdown
end

return Module
