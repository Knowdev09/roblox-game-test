--!strict

export type Bundle = {
	Minutes: number,
	MinimumCash: number,
}

--[[
	Cash a bundle gives: its minutes of the player's income, and at least its
	minimum, which grows with every rebirth so it stays worth something before
	the first floor earns again.
]]
return function(
	bundle: Bundle,
	incomePerSecond: number,
	rebirths: number,
	minimumGrowth: number
): number
	return math.floor(
		math.max(
			incomePerSecond * bundle.Minutes * 60,
			bundle.MinimumCash * minimumGrowth ^ rebirths
		)
	)
end
