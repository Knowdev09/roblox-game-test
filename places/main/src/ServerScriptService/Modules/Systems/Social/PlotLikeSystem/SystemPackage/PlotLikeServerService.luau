--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const PlotLikeSharedService = require("./PlotLikeSharedService")

type Vote = PlotLikeSharedService.Vote

const VOTE_COOLDOWN = 0.5
const FETCH_COOLDOWN = 2

local Module = setmetatable({}, PlotLikeSharedService)

local function publishAsync(player: Player)
	const data = DataServerService:WaitForDataAsync(player)
	if not data then
		return
	end
	local function show(votes: any)
		player:SetAttribute(PlotLikeSharedService.LIKES_ATTRIBUTE, votes.Likes)
		player:SetAttribute(PlotLikeSharedService.DISLIKES_ATTRIBUTE, votes.Dislikes)
	end
	show(data.PlotVotes())
	data.PlotVotes.Changed(show)
end

local function countField(vote: string): string
	return if vote == "Like" then "Likes" else "Dislikes"
end

--[[
	Client request: the votes this player gave, by owner user id.
]]
function Module:RequestGiven(player: Player): { [string]: Vote }?
	if not RateLimit.allow(player, "PlotVotesGiven", FETCH_COOLDOWN) then
		return nil
	end
	const data = DataServerService:GetData(player)
	return if data then data.PlotVotes().Given :: any else nil
end

--[[
	Client request: likes or dislikes the plot of an owner in this server.
	The same vote again takes it back. Returns the player's vote now, NO_VOTE,
	or nil when refused.
]]
function Module:RequestVote(player: Player, ownerId: unknown, vote: unknown): string?
	if
		typeof(ownerId) ~= "number"
		or (vote ~= "Like" and vote ~= "Dislike")
		or ownerId == player.UserId
		or not RateLimit.allow(player, "PlotVote", VOTE_COOLDOWN)
	then
		return nil
	end
	const owner = Players:GetPlayerByUserId(ownerId)
	const voterData = DataServerService:GetData(player)
	const ownerData = if owner then DataServerService:GetData(owner) else nil
	if not voterData or not ownerData then
		return nil
	end
	const key = tostring(ownerId)
	const voterVotes = table.clone(voterData.PlotVotes())
	const given = table.clone(voterVotes.Given)
	const old = (given[key] :: any) :: Vote?
	const new: Vote? = if old == vote then nil else vote :: Vote

	const ownerVotes = table.clone(ownerData.PlotVotes()) :: any
	if old then
		const field = countField(old)
		ownerVotes[field] = math.max(ownerVotes[field] - 1, 0)
	end
	if new then
		const field = countField(new)
		ownerVotes[field] += 1
	end
	given[key] = new
	voterVotes.Given = given
	-- shortcut: Given grows by one entry per owner ever voted on; prune old
	-- entries if saves near the DataStore size limit.
	voterData.PlotVotes(voterVotes)
	ownerData.PlotVotes(ownerVotes)
	return new or PlotLikeSharedService.NO_VOTE
end

function Module:Init()
	Networker.server.new(
		"PlotLike",
		Module :: any,
		{ Module.RequestGiven :: any, Module.RequestVote :: any }
	)
	Players.PlayerAdded:Connect(publishAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(publishAsync, player)
	end
end

return Module
