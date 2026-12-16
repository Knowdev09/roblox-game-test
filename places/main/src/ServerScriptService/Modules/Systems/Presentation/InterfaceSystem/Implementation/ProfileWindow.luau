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

const DrawnParts = require("./DrawnParts")
const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceParts = require("./InterfaceParts")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

type Profile = ProfileSharedService.Profile
type Card = ProfileSharedService.Card

const cleanup = Vide.cleanup
const create = Vide.create
const effect = Vide.effect
const indexes = Vide.indexes
const source = Vide.source

const WINDOW_NAME = "Profile"
const SIZE = 600
const TITLE_HEIGHT = 78
const PADDING = 14
const GAP = 10
const SIDE_WIDTH = 200
const SIDE_HEIGHT = 262
const TILE_SIZE = Vector2.new(118, 126)
const TAB_HEIGHT = 40
const CARD_SIZE = Vector2.new(180, 150)
const TITLE_COLOR = Color3.fromRGB(255, 140, 20)
const TILE_COLOR = Color3.fromRGB(42, 44, 58)
const TAB_ON_COLOR = Color3.fromRGB(255, 150, 30)
const TAB_OFF_COLOR = Color3.fromRGB(60, 62, 78)
const GOLD = Color3.fromRGB(255, 210, 60)
const GREEN = Color3.fromRGB(91, 230, 91)
const CLOSE_IMAGE = "rbxassetid://97804887909645"
const CLOSE_OFFSET = Vector2.new(832, 0)
const CLOSE_SIZE = Vector2.new(45, 47)
-- Stat tiles in reading order: icon art and how the value reads.
const STATS: { { Image: string, Offset: Vector2?, RectSize: Vector2?, Label: string, Read: (Profile) -> string } } =
	{
		{
			Image = DrawnParts.Atlas,
			Offset = Vector2.new(0, 130),
			Label = "Cash earned",
			Read = function(profile: Profile)
				return InterfaceFormat.formatCash(profile.TotalEarned)
			end,
		},
		{
			Image = "rbxassetid://116488894039219",
			Label = "Rebirths",
			Read = function(profile: Profile)
				return tostring(profile.Rebirths)
			end,
		},
		{
			Image = "rbxassetid://84037083525596",
			Label = "Level",
			Read = function(profile: Profile)
				return tostring(profile.Level)
			end,
		},
		{
			Image = DrawnParts.Atlas,
			Offset = Vector2.new(130, 0),
			Label = "Brainrots found",
			Read = function(profile: Profile)
				return `{profile.Found} / {#BrainrotCatalog.Brainrots * #BrainrotCatalog.Mutations}`
			end,
		},
		{
			Image = "rbxassetid://97528475025798",
			Label = "Managers owned",
			Read = function(profile: Profile)
				return tostring(profile.ManagersOwned)
			end,
		},
		{
			Image = "rbxassetid://119656394619012",
			Offset = Vector2.new(560, 0),
			RectSize = Vector2.new(64, 64),
			Label = "Play time",
			Read = function(profile: Profile)
				const minutes = profile.PlayTime // 60
				return if minutes >= 60 then `{minutes // 60}h {minutes % 60}m` else `{minutes}m`
			end,
		},
	}

local Module = {}

Module.Images = { CLOSE_IMAGE }
for _, stat in STATS do
	if not table.find(Module.Images, stat.Image) then
		table.insert(Module.Images, stat.Image)
	end
end

const shownUserId = source(nil :: number?)
const profile = source(nil :: Profile?)
const tab = source("Brainrots" :: "Brainrots" | "Managers")

--[[
	Opens the profile of a player in this server.
]]
function Module.open(player: Player)
	shownUserId(player.UserId)
	profile(nil)
	tab("Brainrots")
	InterfaceClientService:OpenWindow(WINDOW_NAME)
end

local function text(props: { [any]: any }): TextLabel
	return DrawnParts.outlined(props)
end

-- A brainrot's or manager's card: picture, name, rarity and one figure.
local function card(kind: () -> "Brainrot" | "Manager", item: () -> Card, order: number): Frame
	local function details(): (string, string, string, string, Vector2, Vector2)
		const key = item().Key
		if kind() == "Brainrot" then
			const entry = BrainrotCatalog.getEntry(key)
			if not entry then
				return "", "", "", "", Vector2.zero, Vector2.zero
			end
			const image, offset, size = BrainrotCatalog.smallPicture(entry.Mutation, entry.Name)
			const name = if entry.Mutation == "Normal"
				then entry.Name
				else `{entry.Mutation} {entry.Name}`
			return name,
				entry.Rarity,
				InterfaceFormat.formatCash(item().Amount),
				image,
				offset,
				size
		end
		const manager = ManagerSharedService:GetManager(key)
		if not manager then
			return "", "", "", "", Vector2.zero, Vector2.zero
		end
		return manager.Name,
			manager.Rarity,
			`x{item().Amount}`,
			ManagerSharedService.picture(manager),
			Vector2.zero,
			Vector2.zero
	end

	return DrawnParts.panel({
		BackgroundColor3 = TILE_COLOR,
		LayoutOrder = order,
		Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y),
		create("ImageLabel")({
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Image = function()
				return (select(4, details()))
			end,
			ImageRectOffset = function()
				return (select(5, details()))
			end,
			ImageRectSize = function()
				return (select(6, details()))
			end,
			Position = UDim2.new(0.5, 0, 0, 6),
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(76, 76),
		}),
		create("Frame")({
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 82),
			Size = UDim2.new(1, 0, 0, 66),
			create("UIListLayout")({ HorizontalAlignment = Enum.HorizontalAlignment.Center }),
			text({
				AutomaticSize = Enum.AutomaticSize.None,
				Size = UDim2.new(1, -8, 0, 22),
				Text = function()
					return (details())
				end,
				TextScaled = true,
				LayoutOrder = 1,
			}),
			text({
				Size = UDim2.fromOffset(0, 20),
				Text = function()
					return (select(2, details()))
				end,
				TextColor3 = function()
					return InterfaceParts.RarityColors[select(2, details())] or Color3.new(1, 1, 1)
				end,
				TextSize = 17,
				LayoutOrder = 2,
			}),
			text({
				Size = UDim2.fromOffset(0, 22),
				Text = function()
					return (select(3, details()))
				end,
				TextColor3 = GREEN,
				TextSize = 19,
				LayoutOrder = 3,
			}),
		}),
	})
end

--[[
	The window. Edit opens the profile editor; it shows on the player's own
	profile only.
]]
function Module.build(edit: () -> ()): Instance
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
	local function banner(): Color3
		const shown = profile()
		return ProfileSharedService.BannerColors[if shown then shown.BannerColor else 1]
			or ProfileSharedService.BannerColors[1]
	end

	const tiles = {}
	for index, stat in STATS do
		table.insert(
			tiles,
			DrawnParts.panel({
				BackgroundColor3 = TILE_COLOR,
				LayoutOrder = index,
				Size = UDim2.fromOffset(TILE_SIZE.X, TILE_SIZE.Y),
				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
				DrawnParts.icon(stat.Image, 50, stat.Offset, stat.RectSize),
				text({
					Size = UDim2.fromOffset(0, 32),
					Text = read(stat.Read),
					TextSize = 26,
					LayoutOrder = 2,
				}),
				text({
					Size = UDim2.fromOffset(0, 20),
					Text = stat.Label,
					TextColor3 = Color3.fromRGB(210, 210, 220),
					TextSize = 15,
					LayoutOrder = 3,
				}),
			})
		)
	end

	local function tabButton(name: "Brainrots" | "Managers", label: string, x: number): Instance
		return DrawnParts.button(
			{
				Position = UDim2.fromOffset(x, TITLE_HEIGHT + PADDING + SIDE_HEIGHT + GAP),
				Size = UDim2.fromOffset(200, TAB_HEIGHT),
			},
			{
				AutoButtonColor = false,
				BackgroundColor3 = function()
					return if tab() == name then TAB_ON_COLOR else TAB_OFF_COLOR
				end,
				BackgroundTransparency = 0,
			},
			DrawnParts.labelFace(label, 22),
			function()
				tab(name)
			end
		)
	end

	local function cards(): { Card }
		const shown = profile()
		if not shown then
			return {}
		end
		return if tab() == "Brainrots" then shown.Brainrots else shown.Managers
	end

	return create("Frame")({
		Name = "ProfileWindow",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOpen,
		ZIndex = 10,

		DrawnParts.panel({
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			ClipsDescendants = true,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(SIZE, SIZE),
			create("UIScale")({
				Scale = InterfaceScreen.windowScale(SIZE, Vector2.new(SIZE, SIZE)),
			}),

			-- Title bar.
			create("Frame")({
				BackgroundColor3 = TITLE_COLOR,
				Size = UDim2.fromOffset(SIZE, TITLE_HEIGHT),
				create("UICorner")({ CornerRadius = UDim.new(0, 16) }),
				text({
					Position = UDim2.fromOffset(PADDING + 10, 0),
					Size = UDim2.fromOffset(0, TITLE_HEIGHT),
					Text = "Profile",
					TextSize = 40,
				}),
				DrawnParts.button({
					Position = UDim2.fromOffset(SIZE - 210, 16),
					Size = UDim2.fromOffset(110, 48),
					Visible = function()
						return shownUserId() == Players.LocalPlayer.UserId
					end,
				}, {
					AutoButtonColor = false,
					BackgroundColor3 = GOLD,
					BackgroundTransparency = 0,
				}, DrawnParts.labelFace("Edit", 26), edit),
				DrawnParts.button({
					Position = UDim2.fromOffset(SIZE - 82, 12),
					Size = UDim2.fromOffset(CLOSE_SIZE.X * 1.2, CLOSE_SIZE.Y * 1.2),
				}, {
					AutoButtonColor = false,
					BackgroundTransparency = 1,
					Image = CLOSE_IMAGE,
					ImageRectOffset = CLOSE_OFFSET,
					ImageRectSize = CLOSE_SIZE,
				}, {}, function()
					InterfaceClientService:CloseWindow()
				end),
			}),

			-- Who they are, on their banner color.
			DrawnParts.panel({
				BackgroundColor3 = banner,
				Position = UDim2.fromOffset(PADDING, TITLE_HEIGHT + PADDING),
				Size = UDim2.fromOffset(SIDE_WIDTH, SIDE_HEIGHT),
				create("UIGradient")({
					Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 110, 110)),
					Rotation = 90,
				}),
				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 2),
				}),
				create("UIPadding")({ PaddingTop = UDim.new(0, 10) }),
				create("ImageLabel")({
					BackgroundColor3 = Color3.fromRGB(30, 50, 120),
					Image = function()
						const userId = shownUserId()
						return if userId
							then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
							else ""
					end,
					Size = UDim2.fromOffset(130, 130),
					LayoutOrder = 1,
					create("UICorner")({ CornerRadius = UDim.new(0, 12) }),
				}),
				text({
					AutomaticSize = Enum.AutomaticSize.None,
					Size = UDim2.new(1, -10, 0, 30),
					Text = function()
						const shown = player()
						return if shown then shown.DisplayName else ""
					end,
					TextScaled = true,
					LayoutOrder = 2,
				}),
				text({
					Size = UDim2.fromOffset(0, 18),
					Text = function()
						const shown = player()
						return if shown then `@{shown.Name}` else ""
					end,
					TextColor3 = Color3.fromRGB(220, 220, 230),
					TextSize = 15,
					LayoutOrder = 3,
				}),
				text({
					Size = UDim2.fromOffset(0, 22),
					Text = function()
						const shown = player()
						const title = if shown
							then shown:GetAttribute(TitleSharedService.EQUIPPED_ATTRIBUTE)
							else nil
						return if typeof(title) == "string" then title else ""
					end,
					TextColor3 = GOLD,
					TextSize = 19,
					LayoutOrder = 4,
				}),
				text({
					AutomaticSize = Enum.AutomaticSize.None,
					Size = UDim2.new(1, -12, 0, 40),
					Text = function()
						const shown = profile()
						return if shown and shown.Bio ~= "" then `"{shown.Bio}"` else ""
					end,
					TextSize = 15,
					TextWrapped = true,
					LayoutOrder = 5,
				}),
			}),

			-- Stats, three to a row.
			create("Frame")({
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(PADDING + SIDE_WIDTH + GAP, TITLE_HEIGHT + PADDING),
				Size = UDim2.fromOffset(TILE_SIZE.X * 3 + GAP * 2, SIDE_HEIGHT),
				create("UIGridLayout")({
					CellPadding = UDim2.fromOffset(GAP, GAP),
					CellSize = UDim2.fromOffset(TILE_SIZE.X, TILE_SIZE.Y),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				tiles,
			}),

			tabButton("Brainrots", "Best Brainrots", PADDING),
			tabButton("Managers", "Managers", PADDING + 210),

			-- Cards for the open tab, scrolling sideways.
			create("ScrollingFrame")({
				AutomaticCanvasSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				CanvasSize = UDim2.new(),
				Position = UDim2.fromOffset(
					PADDING,
					TITLE_HEIGHT + PADDING + SIDE_HEIGHT + GAP + TAB_HEIGHT + GAP
				),
				ScrollBarThickness = 6,
				ScrollingDirection = Enum.ScrollingDirection.X,
				Size = UDim2.fromOffset(SIZE - PADDING * 2, CARD_SIZE.Y + 12),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, GAP),
				}),
				indexes(cards, function(item: () -> Card, index: number)
					return card(function()
						return if tab() == "Brainrots" then "Brainrot" else "Manager"
					end, item, index)
				end),
				text({
					Size = UDim2.fromOffset(0, CARD_SIZE.Y),
					Text = function()
						return if profile() and #cards() == 0
							then (if tab() == "Brainrots"
								then "No brainrots yet"
								else "No managers yet")
							else ""
					end,
					TextColor3 = Color3.fromRGB(200, 200, 210),
					TextSize = 22,
					LayoutOrder = 100,
				}),
			}),
		}),
	})
end

return Module
