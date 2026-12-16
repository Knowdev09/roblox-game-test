--!strict

--[[
	The list of players in the server, in place of Roblox's own. It slides
	out from the right edge by its arrow tab and starts closed: open, it
	covers the right side of the screen. Clicking a player opens a card about
	them beside the list.
]]

const Players = game:GetService("Players")
const StarterGui = game:GetService("StarterGui")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const PlayerListLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/PlayerList2")

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const InterfaceParts = require("./InterfaceParts")
const PlayerPopover = require("./PlayerPopover")

const cleanup = Vide.cleanup
const create = Vide.create
const derive = Vide.derive
const source = Vide.source
const spring = Vide.spring
const values = Vide.values

const LIST = "Players/List"
-- The design's rows: the player's own, everyone else's, and one whose card
-- is open.
const OWN_ROW = "Player1"
const OTHER_ROW = "Player2"
const SELECTED_ROW = "Player3"
-- PLACEHOLDER: who gets the Owner chat tag.
const OWNER_IDS = { 3039420771 }
const CORE_GUI_ATTEMPTS = 10
const PANEL = "Players"
const SLIDE_PERIOD = 0.3
const POPOVER_GAP = 8

local Module = {}

Module.Layout = PlayerListLayout :: any

const isOpen = source(false)
-- The player whose card is open, and how far down the list their row is.
const popoverTarget = source(nil :: Player?)
const popoverTop = source(0)

--[[
	Opens a player's profile from their card. Set by the screen that shows
	profiles.
]]
Module.ShowProfile = nil :: ((player: Player) -> ())?

--[[
	Whether the user gets the Owner chat tag.
]]
function Module.isOwner(userId: number): boolean
	return table.find(OWNER_IDS, userId) ~= nil
end

--[[
	Whether the list shows. Read it inside a binding to follow it.
]]
function Module.isShown(): boolean
	return isOpen()
end

function Module.toggle()
	isOpen(not isOpen())
	popoverTarget(nil)
end

-- The player's own row first, then by name.
local function readPlayers(): { Player }
	const list = Players:GetPlayers()
	table.sort(list, function(a: Player, b: Player)
		if (a == Players.LocalPlayer) ~= (b == Players.LocalPlayer) then
			return a == Players.LocalPlayer
		end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	return list
end

-- A player's level, from the attribute ProfileServerService keeps.
local function levelText(player: Player): () -> string
	const level = source(player:GetAttribute("Level"))
	cleanup(player:GetAttributeChangedSignal("Level"):Connect(function()
		level(player:GetAttribute("Level"))
	end))
	return function()
		const value = level()
		return if typeof(value) == "number" then `Lv {value}` else ""
	end
end

local function buildRow(player: Player, order: () -> number): Instance
	const isOwn = player == Players.LocalPlayer
	const design =
		InterfaceParts.nodeAt(Module.Layout, `{LIST}/{if isOwn then OWN_ROW else OTHER_ROW}`)
	const selectedArt =
		InterfaceParts.nodeAt(Module.Layout, `{LIST}/{SELECTED_ROW}/Background`).Properties
	const isSelected = derive(function()
		return popoverTarget() == player
	end)
	const art = InterfaceParts.nodeAt(design, "Background").Properties
	const displayName =
		InterfaceParts.fitText(InterfaceParts.nodeAt(design, "Background/DisplayName"))
	displayName.Text = if isOwn then "You" else player.DisplayName
	const username = InterfaceParts.fitText(InterfaceParts.nodeAt(design, "Background/Username"))
	username.Text = `@{player.Name}`
	local row: Instance
	row = InterfaceLayout.render(design, {
		[""] = {
			Name = player.Name,
			LayoutOrder = order,
			create("TextButton")({
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Text = "",
				ZIndex = 10,
				Activated = function()
					if popoverTarget() == player then
						popoverTarget(nil)
						return
					end
					const panel = row:FindFirstAncestor(PANEL) :: GuiObject?
					if panel then
						const scale = panel.AbsoluteSize.X / (panel :: any).Size.X.Offset
						popoverTop(
							((row :: GuiObject).AbsolutePosition.Y - panel.AbsolutePosition.Y)
								/ scale
						)
					end
					popoverTarget(player)
				end,
			}),
		},
		Background = {
			ImageRectOffset = function()
				return if isSelected() then selectedArt.ImageRectOffset else art.ImageRectOffset
			end,
		},
		["Background/Avatar"] = {
			Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
		},
		["Background/DisplayName"] = displayName,
		["Background/Username"] = username,
		["Background/Level"] = { Text = levelText(player) },
	})
	return row
end

function Module.screen(displayOrder: number): Instance
	const players = source(readPlayers())
	local function refresh()
		players(readPlayers())
	end
	cleanup(Players.PlayerAdded:Connect(refresh))
	const panelNode = InterfaceLayout.find(Module.Layout, PANEL) :: InterfaceLayout.Node
	const designPosition = panelNode.Properties.Position :: UDim2
	const toggleX = (
		(InterfaceLayout.find(panelNode, "Toggle") :: InterfaceLayout.Node).Properties.Position :: UDim2
	).X.Offset
	cleanup(Players.PlayerRemoving:Connect(function(leaving: Player)
		if popoverTarget() == leaving then
			popoverTarget(nil)
		end
		const remaining = readPlayers()
		const index = table.find(remaining, leaving)
		if index then
			table.remove(remaining, index)
		end
		players(remaining)
	end))

	return InterfaceLayout.screen({
		Layout = InterfaceLayout.withoutItems(Module.Layout, LIST),
		Visible = function()
			return not InterfaceClientService:IsHudCovered()
				and InterfaceClientService:IsHudPartShown("PlayerList")
		end,
		DisplayOrder = displayOrder,
		Bindings = {
			[PANEL] = {
				-- Closed, only the tab shows at the screen's edge.
				Position = spring(function()
					const width = (panelNode.Properties.Size :: UDim2).X.Offset
					return if isOpen()
						then designPosition
						else UDim2.new(
							1,
							(width - 4) * InterfaceScreen.partScale(),
							0,
							designPosition.Y.Offset
						)
				end, SLIDE_PERIOD),
				PlayerPopover.build({
					Target = popoverTarget,
					ViewProfile = function(player: Player)
						popoverTarget(nil)
						if Module.ShowProfile then
							Module.ShowProfile(player)
						end
					end,
					Position = function()
						return UDim2.fromOffset(toggleX - POPOVER_GAP, popoverTop())
					end,
				}),
			},
			["Players/Toggle/Button"] = { Activated = Module.toggle },
			["Players/Toggle/Button/Arrow"] = {
				Rotation = spring(function()
					return if isOpen() then 0 else 180
				end, SLIDE_PERIOD),
			},
			["Players/Header/Count"] = {
				Text = function()
					return `{#players()} / {Players.MaxPlayers}`
				end,
			},
			[LIST] = { values(players, buildRow) :: any },
		},
	})
end

--[[
	Turns off Roblox's own list. Yields: Roblox's UI can still be loading, and
	refuses until it is done.
]]
function Module.hideRobloxListAsync()
	for _ = 1, CORE_GUI_ATTEMPTS do
		const ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
		if ok then
			return
		end
		task.wait(1)
	end
end

return Module
