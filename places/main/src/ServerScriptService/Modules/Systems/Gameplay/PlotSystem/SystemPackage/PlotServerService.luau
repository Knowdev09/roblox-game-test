--!strict

--[[
	Gives each player a free plot while they are in the server: they spawn on
	it and its sign shows them.
]]

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const PlotSharedService = require("./PlotSharedService")
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const SPAWN_HEIGHT = 4
const HOME_COOLDOWN = 1
const EMPTY_SIGN_NAME = "Empty"

local Module = setmetatable({}, PlotSharedService)

const owners: { [number]: Player } = {}

local function showOwner(plot: Model, owner: Player?)
	const sign = plot:FindFirstChild("PlotSign")
	if not sign then
		return
	end
	const avatar = sign:FindFirstChild("Avatar", true)
	const name = sign:FindFirstChild("PlayerName", true)
	if avatar and avatar:IsA("ImageLabel") then
		avatar.Image = if owner
			then `rbxthumb://type=AvatarHeadShot&id={owner.UserId}&w=150&h=150`
			else ""
	end
	if name and name:IsA("TextLabel") then
		name.Text = if owner then `{owner.DisplayName}'s` else EMPTY_SIGN_NAME
	end
end

--[[
	Who has the plot, or nil.
]]
function Module:GetOwner(plotId: number): Player?
	return owners[plotId]
end

--[[
	Puts the player's character at their plot's entrance, facing the factory.
]]
function Module:SendHome(player: Player)
	const plot = Module:GetPlot(player)
	const spawnPart = if plot then plot:FindFirstChild("OwnerSpawn") else nil
	const character = player.Character
	if plot and character and spawnPart and spawnPart:IsA("BasePart") then
		const position = spawnPart.Position + Vector3.yAxis * SPAWN_HEIGHT
		character:PivotTo(
			CFrame.lookAlong(position, plot:GetPivot():VectorToWorldSpace(Vector3.zAxis))
		)
	end
end

--[[
	Client request: the HUD's Home button.
]]
function Module:RequestHome(player: Player)
	if RateLimit.allow(player, "RequestHome", HOME_COOLDOWN) then
		Module:SendHome(player)
	end
end

local function onPlayerAdded(player: Player)
	local freeId: number? = nil
	for id in Module:GetPlots() do
		if not owners[id] and (not freeId or id < freeId) then
			freeId = id
		end
	end
	if freeId then
		owners[freeId] = player
		player:SetAttribute(PlotSharedService.PlotAttribute, freeId)
		showOwner(Module:GetPlots()[freeId], player)
	else
		warn(`No free plot for {player.Name}: the server holds more players than plots`)
	end
	local function onCharacterAdded()
		-- Roblox puts the character at its own spawn first.
		task.wait()
		Module:SendHome(player)
	end
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded()
	end
end

function Module:Init()
	Networker.server.new("Plot", Module :: any, { Module.RequestHome } :: any)
	for _, plot in Module:GetPlots() do
		showOwner(plot, nil)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		const id = Module:GetPlotId(player)
		if id and owners[id] == player then
			owners[id] = nil
			showOwner(Module:GetPlots()[id], nil)
		end
	end)
end

return Module
