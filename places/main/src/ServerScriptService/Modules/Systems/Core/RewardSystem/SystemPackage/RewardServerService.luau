--!strict

const RewardTypes = require("./RewardTypes")

type Reward = RewardTypes.Reward
export type Granter = (player: Player, reward: Reward) -> boolean

local Module = {}

const granters: { [string]: Granter } = {}

--[[
	Sets how rewards of one kind are given. The granter returns false when it
	could not give the reward (the player's data is not loaded).
]]
function Module:RegisterGranter(kind: string, granter: Granter)
	granters[kind] = granter
end

--[[
	Gives the player a reward. Returns false if it was not given.
]]
function Module:Grant(player: Player, reward: Reward): boolean
	const granter = granters[reward.Kind]
	if not granter then
		warn(`No granter for reward kind {reward.Kind}`)
		return false
	end
	return granter(player, reward)
end

--[[
	Gives every reward in the list. Returns false if any was not given.
]]
function Module:GrantAll(player: Player, rewards: { Reward }): boolean
	local isAllGiven = true
	for _, reward in rewards do
		if not Module:Grant(player, reward) then
			isAllGiven = false
		end
	end
	return isAllGiven
end

return Module
