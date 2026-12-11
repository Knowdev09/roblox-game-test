--!strict

const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

export type Settings = {
	-- One reward per day, in order; after the last the list starts again.
	Rewards: { RewardTypes.Reward },
	-- Time between claims.
	CooldownSeconds: number,
	-- Not claiming for this long starts the list again from day 1. nil never resets.
	ResetAfterSeconds: number?,
}

export type ClaimState = {
	CanClaim: boolean,
	-- Index in Rewards of the next reward to claim.
	NextDay: number,
	SecondsLeft: number,
	-- Rewards claimed so far, counted from the last reset.
	Claimed: number,
}

local Module = {}
Module.__index = Module

local settings: Settings = {
	Rewards = {},
	CooldownSeconds = 0,
}

function Module:Configure(newSettings: Settings)
	settings = newSettings
end

function Module:GetSettings(): Settings
	return settings
end

--[[
	Whether a reward can be claimed at now, and which, given how many were
	claimed and when the last was.
]]
function Module.getClaimState(
	claimed: number,
	lastClaim: number,
	now: number,
	rules: Settings
): ClaimState
	const count = #rules.Rewards
	const sinceLast = now - lastClaim
	local claimedInCycle = claimed
	if rules.ResetAfterSeconds and lastClaim > 0 and sinceLast >= rules.ResetAfterSeconds then
		claimedInCycle = 0
	end
	const secondsLeft = math.max(rules.CooldownSeconds - sinceLast, 0)
	return {
		CanClaim = count > 0 and secondsLeft == 0,
		NextDay = if count > 0 then claimedInCycle % count + 1 else 0,
		SecondsLeft = secondsLeft,
		Claimed = claimedInCycle,
	}
end

return Module
