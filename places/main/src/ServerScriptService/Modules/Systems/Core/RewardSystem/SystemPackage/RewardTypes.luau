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
	-- For IncomeCash: the least it gives, in place of IncomeCashMinimum.
	Minimum: number?,
}

return {
	-- The least an IncomeCash reward gives (Amount is seconds of the player's
	-- best income), so a new player still gets something.
	IncomeCashMinimum = 50_000,
}
