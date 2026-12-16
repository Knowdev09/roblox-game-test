--!strict

--[[
	Profiles: a few saved stats every player can see (copied to player
	attributes by ProfileServerService), and the profile a player opens from
	the player list.
]]

local Module = {}
Module.__index = Module

-- Saved fields shown to everyone, each under an attribute of the same name.
Module.PublicFields = { "Level", "Rebirths", "TotalEarned" }

-- The banner colors a player can pick, by the number saved.
Module.BannerColors = {
	Color3.fromRGB(64, 160, 255),
	Color3.fromRGB(255, 130, 20),
	Color3.fromRGB(90, 220, 90),
	Color3.fromRGB(240, 60, 150),
	Color3.fromRGB(150, 70, 230),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(20, 170, 150),
	Color3.fromRGB(235, 50, 60),
}

Module.BIO_LENGTH = 40
Module.SHOWCASE_SLOTS = 3
-- How many brainrots and managers a profile lists.
Module.LIST_LENGTH = 6

export type Card = {
	-- An item key for a brainrot, a manager key for a manager.
	Key: string,
	-- What a brainrot sells for, or how many copies of a manager.
	Amount: number,
}

export type Profile = {
	UserId: number,
	Level: number,
	Rebirths: number,
	TotalEarned: number,
	PlayTime: number,
	Found: number,
	ManagersOwned: number,
	Bio: string,
	BannerColor: number,
	-- The showcase first, then the most valuable others.
	Brainrots: { Card },
	Managers: { Card },
}

return Module
