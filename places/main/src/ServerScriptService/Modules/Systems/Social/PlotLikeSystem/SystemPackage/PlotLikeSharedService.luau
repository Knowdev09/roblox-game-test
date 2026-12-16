--!strict

--[[
	Plot likes: each player gives every other plot owner one like or one
	dislike. The owner's totals ride on their player as attributes.
]]

export type Vote = "Like" | "Dislike"

local Module = {}
Module.__index = Module

Module.LIKES_ATTRIBUTE = "PlotLikes"
Module.DISLIKES_ATTRIBUTE = "PlotDislikes"
-- What RequestVote returns when the player now has no vote on that plot.
Module.NO_VOTE = "None"

return Module
