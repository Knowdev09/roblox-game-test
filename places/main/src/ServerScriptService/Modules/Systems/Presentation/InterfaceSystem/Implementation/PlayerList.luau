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

const MarketplaceSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceSharedService"
)

const PlayerListLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/PlayerList")

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const DrawnParts = require("./DrawnParts")
const InterfaceParts = require("./InterfaceParts")
const PlayerPopover = require("./PlayerPopover")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
const spring = Vide.spring
const values = Vide.values

const LIST = "Players/List"
-- The design's art for the player's own row, and for everyone else's.
const OWN_ROW = "Player1"
const OTHER_ROW = "Player2"
-- PLACEHOLDER: who gets the Owner badge.
const OWNER_IDS = { 3039420771 }
const VIP_ATTRIBUTE = MarketplaceSharedService.PASS_ATTRIBUTE_PREFIX .. "VIP"
const CORE_GUI_ATTEMPTS = 10
const PANEL = "Players"
const TOGGLE_IMAGE = "rbxassetid://135277353771331"
const TOGGLE_SIZE = 62
-- The tab sits left of the list's header, overlapping it slightly.
const TOGGLE_POSITION = Vector2.new(-58, 6)
const LEVEL_COLOR = Color3.fromRGB(110, 210, 255)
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
	Whether the list shows. Read it inside a binding to follow it.
]]
--[[
	Whether the user gets the Owner badge.
]]
function Module.isOwner(userId: number): boolean
	return table.find(OWNER_IDS, userId) ~= nil
end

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

local function withImage(image: string, properties: { [string]: any }): { [string]: any }
	const merged = InterfaceParts.image(image)
	for key, value in properties do
		merged[key] = value
	end
	return merged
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
	const design = InterfaceParts.nodeAt(
		Module.Layout,
		`{LIST}/{if player == Players.LocalPlayer then OWN_ROW else OTHER_ROW}`
	)
	const isVip = source(player:GetAttribute(VIP_ATTRIBUTE) == true)
	cleanup(player:GetAttributeChangedSignal(VIP_ATTRIBUTE):Connect(function()
		isVip(player:GetAttribute(VIP_ATTRIBUTE) == true)
	end))
	const isPremium = source(player.MembershipType == Enum.MembershipType.Premium)
	cleanup(player:GetPropertyChangedSignal("MembershipType"):Connect(function()
		isPremium(player.MembershipType == Enum.MembershipType.Premium)
	end))
	const displayName =
		InterfaceParts.fitText(InterfaceParts.nodeAt(design, "Background/DisplayName"))
	displayName.Text = player.DisplayName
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
		["Background/Avatar"] = {
			Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
		},
		["Background/DisplayName"] = displayName,
		["Background/Username"] = username,
		["Background/Badges/Owner"] = withImage(InterfaceParts.Art.BadgeOwner, {
			Visible = Module.isOwner(player.UserId),
		}),
		["Background/Badges/VIP"] = withImage(InterfaceParts.Art.BadgeVip, { Visible = isVip }),
		["Background/Badges/Premium"] = { Visible = isPremium },
		["Background/Badges/Verified"] = { Visible = player.HasVerifiedBadge },
		-- Last in the right-aligned badges, so it stays in view.
		["Background/Badges"] = {
			DrawnParts.outlined({
				LayoutOrder = 100,
				Size = UDim2.fromOffset(0, 34),
				Text = levelText(player),
				TextColor3 = LEVEL_COLOR,
				TextSize = 20,
			}),
		},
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
				DrawnParts.button({
					Name = "Toggle",
					Position = UDim2.fromOffset(TOGGLE_POSITION.X, TOGGLE_POSITION.Y),
					Size = UDim2.fromOffset(TOGGLE_SIZE, TOGGLE_SIZE),
				}, {
					AutoButtonColor = false,
					BackgroundTransparency = 1,
					Image = TOGGLE_IMAGE,
					Rotation = spring(function()
						return if isOpen() then 180 else 0
					end, SLIDE_PERIOD),
				}, {}, Module.toggle),
				PlayerPopover.build({
					Target = popoverTarget,
					ViewProfile = function(player: Player)
						popoverTarget(nil)
						if Module.ShowProfile then
							Module.ShowProfile(player)
						end
					end,
					Position = function()
						return UDim2.fromOffset(TOGGLE_POSITION.X - POPOVER_GAP, popoverTop())
					end,
				}),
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
