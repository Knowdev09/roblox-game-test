--!strict

const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

export type ClaimResult = "Claimed" | "NotInGroup" | "AlreadyClaimed" | "TryAgain"

export type Settings = {
	-- The Roblox group to join. 0 until the group exists.
	GroupId: number,
	Rewards: { RewardTypes.Reward },
}

local Module = {}
Module.__index = Module

local settings: Settings = {
	GroupId = 0,
	Rewards = {},
}

function Module:Configure(newSettings: Settings)
	settings = newSettings
end

function Module:GetSettings(): Settings
	return settings
end

return Module
