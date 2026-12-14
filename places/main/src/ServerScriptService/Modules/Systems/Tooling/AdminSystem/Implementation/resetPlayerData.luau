--!strict

-- What a reset never takes: anything bought or collected for good, the
-- records that stop a purchase being given twice or lost, and the player's
-- own settings.
const KEPT = {
	"Receipts",
	"GiftedPasses",
	"GiftTargets",
	"GiftPurchases",
	"PassRewardsGiven",
	"Boosts",
	"Potions",
	"Settings",
}

--[[
	A new player's data, with what a reset keeps taken from current. Managers
	stay owned but leave their floors.
]]
local function resetPlayerData(
	current: { [string]: any },
	template: { [string]: any }
): { [string]: any }
	const fresh = table.clone(template)
	for _, key in KEPT do
		if current[key] ~= nil then
			fresh[key] = current[key]
		end
	end
	const managers = current.Managers
	if managers then
		fresh.Managers = { Owned = managers.Owned or {}, Assigned = {} }
	end
	return fresh
end

return resetPlayerData
