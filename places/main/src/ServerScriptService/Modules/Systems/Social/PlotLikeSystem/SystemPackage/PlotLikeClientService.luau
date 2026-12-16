--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const PlotLikeSharedService = require("./PlotLikeSharedService")

type Vote = PlotLikeSharedService.Vote

local Module = setmetatable({}, PlotLikeSharedService)

local network: Networker.Client? = nil

local function getNetwork(): Networker.Client
	if not network then
		network = Networker.client.new("PlotLike", Module :: any)
	end
	return network :: Networker.Client
end

--[[
	The votes the local player gave, by owner user id, or nil when refused.
	Yields.
]]
function Module:FetchGivenAsync(): { [string]: Vote }?
	return getNetwork():fetch("RequestGiven")
end

--[[
	Likes or dislikes an owner's plot; the same vote again takes it back.
	Returns the vote now, NO_VOTE, or nil when refused. Yields.
]]
function Module:VoteAsync(ownerId: number, vote: Vote): string?
	return getNetwork():fetch("RequestVote", ownerId, vote)
end

return Module
