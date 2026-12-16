--!strict

--[[
	The like and dislike sign above each owned plot's sign, from the
	PlotLikeSign design.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)
const InterfaceLayout = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceLayout"
)
const Motion = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/Motion"
)
const PlotSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotSharedService"
)
const PlotLikeSignLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/World/PlotLikeSign")

const PlotLikeClientService = require("../SystemPackage/PlotLikeClientService")
const PlotLikeSharedService = require("../SystemPackage/PlotLikeSharedService")

type Vote = PlotLikeSharedService.Vote

const cleanup = Vide.cleanup
const create = Vide.create
const derive = Vide.derive
const mount = Vide.mount
const source = Vide.source
const values = Vide.values

-- Studs between the top of the plot sign and the bottom of this one.
const ABOVE_SIGN = 0.5
-- The design's motion: the pressed button pulses, and a count pops when it
-- changes.
const PRESS_SIZE = 1.12
const COUNT_SIZE = 1.25

local Module = {}

local function attributeOf(player: Player, name: string): () -> any
	const value = source(player:GetAttribute(name) :: any)
	cleanup(player:GetAttributeChangedSignal(name):Connect(function()
		value(player:GetAttribute(name))
	end))
	return value
end

local function signScreen(plotId: number?): BasePart?
	const plot = if plotId then PlotSharedService:GetPlots()[plotId] else nil
	const sign = if plot then plot:FindFirstChild("PlotSign") else nil
	const screen = if sign then sign:FindFirstChild("Screen") else nil
	return if screen and screen:IsA("BasePart") then screen else nil
end

local function count(amount: number?): string
	-- formatCash's text without its "$".
	return string.sub(InterfaceFormat.formatCash(amount or 0), 2)
end

local function buildSign(
	owner: Player,
	given: Vide.Source<{ [string]: Vote }>,
	mapChanged: () -> number
): Instance
	const key = tostring(owner.UserId)
	const plotId = attributeOf(owner, PlotSharedService.PlotAttribute)
	const likes = attributeOf(owner, PlotLikeClientService.LIKES_ATTRIBUTE)
	const dislikes = attributeOf(owner, PlotLikeClientService.DISLIKES_ATTRIBUTE)
	const screen = derive(function()
		mapChanged()
		return signScreen(plotId())
	end)
	local function myVote(): Vote?
		return given()[key]
	end
	local function vote(kind: Vote)
		if owner == Players.LocalPlayer then
			return
		end
		task.spawn(function()
			const result = PlotLikeClientService:VoteAsync(owner.UserId, kind)
			if result then
				const nextGiven = table.clone(given()) :: { [string]: Vote? }
				nextGiven[key] = if result == PlotLikeClientService.NO_VOTE
					then nil
					else result :: Vote
				given(nextGiven :: any)
			end
		end)
	end
	local function side(kind: Vote, amount: () -> number?): InterfaceLayout.Bindings
		const design = PlotLikeSignLayout :: any
		return {
			[kind] = {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = Motion.centeredPosition(InterfaceLayout.find(design, kind) :: any),
				create("UIScale")({
					Scale = Motion.kick(function()
						return myVote() == kind
					end, PRESS_SIZE),
				}),
			},
			[`{kind}/Button`] = {
				Activated = function()
					vote(kind)
				end,
			},
			[`{kind}/Button/On`] = {
				Visible = function()
					return myVote() == kind
				end,
			},
			[`{kind}/Button/Off`] = {
				Visible = function()
					return myVote() ~= kind
				end,
			},
			[`{kind}/Button/Count`] = {
				Text = function()
					return count(amount())
				end,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = Motion.centeredPosition(
					InterfaceLayout.find(design, `{kind}/Button/Count`) :: any
				),
				create("UIScale")({ Scale = Motion.kick(amount, COUNT_SIZE) }),
			},
		}
	end

	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Name = owner.Name,
			Adornee = screen,
			Enabled = function()
				return screen() ~= nil
			end,
			ResetOnSpawn = false,
			-- The bottom edge sits on the point, so it never covers the sign.
			SizeOffset = Vector2.new(0, 0.5),
			StudsOffset = Vector3.zero,
			StudsOffsetWorldSpace = function()
				const part = screen()
				return Vector3.new(0, if part then part.Size.Y / 2 + ABOVE_SIGN else 0, 0)
			end,
		},
		Owner = { Text = `{owner.DisplayName}'s Plot` },
	}
	for path, properties in side("Like", likes) do
		bindings[path] = properties
	end
	for path, properties in side("Dislike", dislikes) do
		bindings[path] = properties
	end
	return InterfaceLayout.render(PlotLikeSignLayout :: any, bindings)
end

function Module:Start()
	task.spawn(function()
		const playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		mount(function()
			const players = source(Players:GetPlayers())
			const given = source({} :: { [string]: Vote })
			-- Plot signs stream in and out, so each sign looks for its part
			-- again when one does.
			const mapChanged = source(0)
			local function onStreamed(instance: Instance)
				if instance.Name == "Screen" then
					mapChanged(mapChanged() + 1)
				end
			end
			cleanup(workspace.DescendantAdded:Connect(onStreamed))
			cleanup(workspace.DescendantRemoving:Connect(function(instance: Instance)
				-- The part is still in place while this runs.
				task.defer(onStreamed, instance)
			end))
			local function refresh()
				players(Players:GetPlayers())
			end
			cleanup(Players.PlayerAdded:Connect(refresh))
			cleanup(Players.PlayerRemoving:Connect(function()
				-- The leaving player is still listed while this runs.
				task.defer(refresh)
			end))
			task.defer(function()
				const fetched = PlotLikeClientService:FetchGivenAsync()
				if fetched then
					given(fetched)
				end
			end)
			return create("Folder")({
				Name = "PlotLikeSigns",

				values(players, function(player: Player)
					return buildSign(player, given, mapChanged)
				end),
			})
		end, playerGui)
	end)
end

return Module
