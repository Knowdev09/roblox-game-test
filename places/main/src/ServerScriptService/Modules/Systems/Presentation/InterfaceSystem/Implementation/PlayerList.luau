--!strict

--[[
	The list of players in the server, in place of Roblox's own. It starts
	hidden: it covers the right side of the screen.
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
const InterfaceParts = require("./InterfaceParts")

const cleanup = Vide.cleanup
const source = Vide.source
const values = Vide.values

const LIST = "Players/List"
-- The design's art for the player's own row, and for everyone else's.
const OWN_ROW = "Player1"
const OTHER_ROW = "Player2"
-- PLACEHOLDER: who gets the Owner badge.
const OWNER_IDS = { 3039420771 }
const VIP_ATTRIBUTE = MarketplaceSharedService.PASS_ATTRIBUTE_PREFIX .. "VIP"
const CORE_GUI_ATTEMPTS = 10

local Module = {}

Module.Layout = PlayerListLayout :: any

const isOpen = source(false)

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
	return InterfaceLayout.render(design, {
		[""] = { Name = player.Name, LayoutOrder = order },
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
	})
end

function Module.screen(displayOrder: number): Instance
	const players = source(readPlayers())
	local function refresh()
		players(readPlayers())
	end
	cleanup(Players.PlayerAdded:Connect(refresh))
	cleanup(Players.PlayerRemoving:Connect(function(leaving: Player)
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
			return isOpen() and not InterfaceClientService:IsHudCovered()
		end,
		DisplayOrder = displayOrder,
		Bindings = {
			["Players/Header/Count"] = {
				Text = function()
					return `{#players()} / {Players.MaxPlayers}`
				end,
			},
			[LIST] = { values(players, buildRow) },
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
