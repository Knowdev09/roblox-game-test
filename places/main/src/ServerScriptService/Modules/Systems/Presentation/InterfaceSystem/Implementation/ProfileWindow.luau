--!strict

--[[
	A player's profile, opened from their card in the player list: who they
	are, their stats, and their best brainrots and managers.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)
const ProfileClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/ProfileSystem/SystemPackage/ProfileClientService"
)
const ProfileSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/ProfileSystem/SystemPackage/ProfileSharedService"
)
const TitleSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleSharedService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceParts = require("./InterfaceParts")
const Motion = require("../SystemPackage/Motion")

type Bindings = InterfaceLayout.Bindings
type Card = ProfileSharedService.Card
type Node = InterfaceLayout.Node
type Profile = ProfileSharedService.Profile

const cleanup = Vide.cleanup
const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source

const WINDOW_NAME = "Profile"
const WINDOW = "Profile/Window"
const CARD_COUNT = 3
const STAT_TILES = { "CashEarned", "Rebirths", "Level", "Found", "Managers", "PlayTime" }
-- The design's motion: tiles pop from 0.25 s, 0.05 s apart; cards slide up
-- 30 px from 0.5 s, 0.08 s apart; the level badge wiggles at 1.1 s.
const TILE_POP_START = 0.25
const TILE_POP_STEP = 0.05
const CARD_SLIDE_FROM = Vector2.new(0, 30)
const CARD_SLIDE_START = 0.5
const CARD_SLIDE_STEP = 0.08
const BADGE_WIGGLE_DEGREES = 10
const BADGE_WIGGLE_START = 1.1
-- The banner art in gray, so the saved banner color tints it.
const BANNER_TINT_IMAGE = "rbxassetid://124301495605857"

const shownUserId = source(nil :: number?)
const profile = source(nil :: Profile?)
const tab = source("Brainrots" :: "Brainrots" | "Managers")

local Module = {}

Module.Images = { BANNER_TINT_IMAGE }

--[[
	Opens the player's own profile editor. Set by the screen setup.
]]
Module.Edit = nil :: (() -> ())?

--[[
	Opens the profile of a player in this server.
]]
function Module.open(player: Player)
	shownUserId(player.UserId)
	profile(nil)
	tab("Brainrots")
	InterfaceClientService:OpenWindow(WINDOW_NAME)
end

local function playTimeText(seconds: number): string
	const minutes = seconds // 60
	return if minutes >= 60 then `{minutes // 60}h {minutes % 60}m` else `{minutes}m`
end

-- What a card shows: name, rarity, figure and picture.
local function cardDetails(kind: "Brainrots" | "Managers", item: Card): { [string]: any }?
	if kind == "Brainrots" then
		const entry = BrainrotCatalog.getEntry(item.Key)
		if not entry then
			return nil
		end
		const image, offset, size = BrainrotCatalog.smallPicture(entry.Mutation, entry.Name)
		return {
			Name = if entry.Mutation == "Normal"
				then entry.Name
				else `{entry.Mutation} {entry.Name}`,
			Rarity = entry.Rarity,
			Figure = InterfaceFormat.formatCash(item.Amount),
			Image = image,
			Offset = offset,
			Size = size,
		}
	end
	const manager = ManagerSharedService:GetManager(item.Key)
	if not manager then
		return nil
	end
	-- Its strongest boost, the way the design writes it: "x1.2 speed".
	local bestKind, best = "Speed", 0
	for boostKind, amount in manager.Boosts do
		if (amount or 0) > best then
			bestKind, best = boostKind, amount or 0
		end
	end
	return {
		Name = manager.Name,
		Rarity = manager.Rarity,
		Figure = string.format(
			"x%g %s",
			math.round((1 + best) * 100) / 100,
			string.lower(bestKind)
		),
		Image = ManagerSharedService.picture(manager),
		Offset = Vector2.zero,
		Size = Vector2.zero,
	}
end

--[[
	What the window's parts show and do.
]]
function Module.bindings(layout: Node): Bindings
	const isOpen = InterfaceClientService:IsWindowOpen(WINDOW_NAME)
	effect(function()
		const userId = shownUserId()
		if not isOpen() or not userId then
			return
		end
		-- Deferred, so a rerun in the same frame (strict mode runs effects
		-- twice) cancels the request before it is sent and hits the rate limit.
		cleanup(task.defer(function()
			profile(ProfileClientService:FetchAsync(userId))
		end))
	end)

	local function player(): Player?
		const userId = shownUserId()
		return if userId then Players:GetPlayerByUserId(userId) else nil
	end
	local function read(reader: (Profile) -> string): () -> string
		return function()
			const shown = profile()
			return if shown then reader(shown) else "..."
		end
	end

	const bindings: Bindings = {
		[`{WINDOW}/Edit`] = {
			Visible = function()
				return shownUserId() == Players.LocalPlayer.UserId
			end,
		},
		[`{WINDOW}/Edit/Button`] = {
			Activated = function()
				if Module.Edit then
					Module.Edit()
				end
			end,
		},
		[`{WINDOW}/Banner`] = {
			Image = BANNER_TINT_IMAGE,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
			ImageColor3 = function()
				const shown = profile()
				return ProfileSharedService.BannerColors[if shown then shown.BannerColor else 1]
					or ProfileSharedService.BannerColors[1]
			end,
		},
		[`{WINDOW}/Banner/Avatar`] = {
			Image = function()
				const userId = shownUserId()
				return if userId
					then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
					else ""
			end,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
		},
		[`{WINDOW}/Banner/DisplayName`] = {
			Text = function()
				const shown = player()
				return if shown then shown.DisplayName else ""
			end,
		},
		[`{WINDOW}/Banner/Username`] = {
			Text = function()
				const shown = player()
				return if shown then `@{shown.Name}` else ""
			end,
		},
		[`{WINDOW}/Banner/Title`] = {
			Text = function()
				const shown = player()
				const title = if shown
					then shown:GetAttribute(TitleSharedService.EQUIPPED_ATTRIBUTE)
					else nil
				return if typeof(title) == "string" then title else ""
			end,
		},
		[`{WINDOW}/Banner/Bio`] = {
			TextWrapped = true,
			Text = function()
				const shown = profile()
				return if shown and shown.Bio ~= "" then `"{shown.Bio}"` else ""
			end,
		},
		[`{WINDOW}/Banner/LevelNumber`] = {
			Text = read(function(shown: Profile)
				return tostring(shown.Level)
			end),
		},
		[`{WINDOW}/CashEarned/Background/Value`] = {
			Text = read(function(shown: Profile)
				return InterfaceFormat.formatCash(shown.TotalEarned)
			end),
		},
		[`{WINDOW}/Rebirths/Background/Value`] = {
			Text = read(function(shown: Profile)
				return tostring(shown.Rebirths)
			end),
		},
		[`{WINDOW}/Level/Background/Value`] = {
			Text = read(function(shown: Profile)
				return tostring(shown.Level)
			end),
		},
		[`{WINDOW}/Found/Background/Value`] = {
			Text = read(function(shown: Profile)
				return `{shown.Found} / {#BrainrotCatalog.Brainrots * #BrainrotCatalog.Mutations}`
			end),
		},
		[`{WINDOW}/Managers/Background/Value`] = {
			Text = read(function(shown: Profile)
				return tostring(shown.ManagersOwned)
			end),
		},
		[`{WINDOW}/PlayTime/Background/Value`] = {
			Text = read(function(shown: Profile)
				return playTimeText(shown.PlayTime)
			end),
		},
		[`{WINDOW}/BestBrainrots/Button`] = {
			Activated = function()
				tab("Brainrots")
			end,
		},
		[`{WINDOW}/BestBrainrots/Button/SelectedFace`] = {
			Visible = function()
				return tab() == "Brainrots"
			end,
		},
		[`{WINDOW}/ManagersTab/Button`] = {
			Activated = function()
				tab("Managers")
			end,
		},
		[`{WINDOW}/ManagersTab/Button/SelectedFace`] = {
			Visible = function()
				return tab() == "Managers"
			end,
		},
	}

	for index = 1, CARD_COUNT do
		const path = `{WINDOW}/Card{index}`
		const details = derive(function(): { [string]: any }?
			const shown = profile()
			if not shown then
				return nil
			end
			const list = if tab() == "Brainrots" then shown.Brainrots else shown.Managers
			const item = list[index]
			return if item then cardDetails(tab(), item) else nil
		end)
		local function field(name: string, fallback: any): () -> any
			return function()
				const current = details()
				return if current then current[name] else fallback
			end
		end
		bindings[path] = {
			Visible = function()
				return details() ~= nil
			end,
		}
		bindings[`{path}/Background/Picture`] = {
			Image = field("Image", ""),
			ImageRectOffset = field("Offset", Vector2.zero),
			ImageRectSize = field("Size", Vector2.zero),
		}
		bindings[`{path}/Background/Name`] =
			InterfaceParts.fitText(InterfaceParts.nodeAt(layout, `{path}/Background/Name`))
		bindings[`{path}/Background/Name`].Text = field("Name", "")
		bindings[`{path}/Background/Line`] = {
			Text = field("Rarity", ""),
			TextColor3 = function()
				const current = details()
				return if current
					then InterfaceParts.RarityColors[current.Rarity] or Color3.new(1, 1, 1)
					else Color3.new(1, 1, 1)
			end,
		}
		bindings[`{path}/Background/Income`] = { Text = field("Figure", "") }
		Motion.offsetAt(
			bindings,
			layout,
			path,
			Motion.slide(isOpen, CARD_SLIDE_FROM, CARD_SLIDE_START + CARD_SLIDE_STEP * (index - 1))
		)
	end
	for index, name in STAT_TILES do
		Motion.scaleAt(
			bindings,
			layout,
			`{WINDOW}/{name}`,
			Motion.pop(isOpen, TILE_POP_START + TILE_POP_STEP * (index - 1))
		)
	end
	bindings[`{WINDOW}/Banner/LevelBadge`] = {
		Rotation = Motion.wiggle(isOpen, BADGE_WIGGLE_DEGREES, BADGE_WIGGLE_START),
	}
	return bindings
end

return Module
