--!strict

--[[
	A reward any system can hand out (daily rewards, codes, the Index, packs).
	Kind picks the granter that gives it, such as "Cash" or "Boost"; Key names
	the thing within that kind, such as which boost.
]]
export type Reward = {
	Kind: string,
	Amount: number,
	Key: string?,
}

return {}
