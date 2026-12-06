--!strict

export type Entry<K> = {
	Key: K,
	Weight: number,
}

local Module = {}

--[[
	Maps a roll in [0, 1) to one entry, each covering a band as wide as its
	share of the total weight, in list order. Weights must be zero or more,
	with a positive total.
]]
function Module.pick<K>(entries: { Entry<K> }, roll: number): K
	local total = 0
	for _, entry in entries do
		total += entry.Weight
	end
	assert(total > 0, "Weights must add up to more than zero")

	local remaining = roll * total
	local lastKey: K? = nil
	for _, entry in entries do
		if entry.Weight <= 0 then
			continue
		end
		remaining -= entry.Weight
		if remaining < 0 then
			return entry.Key
		end
		lastKey = entry.Key
	end
	-- Float rounding can leave a roll near 1 a hair past the last band.
	return lastKey :: K
end

return Module
