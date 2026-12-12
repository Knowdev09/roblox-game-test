--!strict

--[[
	Shows a tag above every player's head, built with vide by the game's
	setup. Each player keeps one tag, which follows them through respawns.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const cleanup = Vide.cleanup
const create = Vide.create
const mount = Vide.mount
const source = Vide.source
const values = Vide.values

-- Builds the BillboardGui for a player. head() is the part to adorn, or nil
-- while the character is gone.
export type TagBuilder = (player: Player, head: () -> BasePart?) -> BillboardGui

local Module = {}

local buildTag: TagBuilder? = nil

local function watchHead(player: Player): () -> BasePart?
	const head = source(nil :: BasePart?)
	local childConnection: RBXScriptConnection? = nil

	local function watchCharacter(character: Model?)
		if childConnection then
			childConnection:Disconnect()
			childConnection = nil
		end
		head(nil)
		if not character then
			return
		end
		-- The head can arrive after the character, and again after streaming.
		childConnection = character.ChildAdded:Connect(function(child: Instance)
			if child.Name == "Head" and child:IsA("BasePart") then
				head(child)
			end
		end)
		const current = character:FindFirstChild("Head")
		if current and current:IsA("BasePart") then
			head(current)
		end
	end

	cleanup(player.CharacterAdded:Connect(watchCharacter))
	cleanup(function()
		if childConnection then
			childConnection:Disconnect()
		end
	end)
	watchCharacter(player.Character)
	return head
end

--[[
	Sets how a player's tag looks. Call it from a setup's Init.
]]
function Module:SetTagBuilder(builder: TagBuilder)
	buildTag = builder
end

function Module:Start()
	const builder = buildTag
	if not builder then
		return
	end
	task.spawn(function()
		const playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		mount(function()
			const players = source(Players:GetPlayers())
			cleanup(Players.PlayerAdded:Connect(function()
				players(Players:GetPlayers())
			end))
			cleanup(Players.PlayerRemoving:Connect(function(leaving: Player)
				const remaining = {}
				for _, player in players() do
					if player ~= leaving then
						table.insert(remaining, player)
					end
				end
				players(remaining)
			end))
			return create("Folder")({
				Name = "OverheadTags",

				values(players, function(player: Player)
					return builder(player, watchHead(player))
				end),
			})
		end, playerGui)
	end)
end

return Module
