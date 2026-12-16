--!strict

--[[
	Edits the local player's profile: bio, banner color, title and the three
	brainrots shown first on it.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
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
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const ProfileWindow = require("./ProfileWindow")

const changed = Vide.changed
const cleanup = Vide.cleanup
const create = Vide.create
const indexes = Vide.indexes
const source = Vide.source

type Status = "Idle" | "Saving" | "Saved" | "Failed"

const WINDOW_NAME = "EditProfile"
const WIDTH = 600
const HEIGHT = 660
const TITLE_HEIGHT = 78
const PADDING = 14
const GAP = 8
const LABEL_HEIGHT = 26
const SWATCH_SIZE = 56
const SLOT_SIZE = 96
const PICK_SIZE = 84
const SAVE_SIZE = Vector2.new(220, 56)
const TITLE_COLOR = Color3.fromRGB(255, 140, 20)
const TILE_COLOR = Color3.fromRGB(42, 44, 58)
const GOLD = Color3.fromRGB(255, 210, 60)
const GREEN = Color3.fromRGB(70, 200, 80)
const RED = Color3.fromRGB(220, 60, 60)
const CLOSE_IMAGE = "rbxassetid://97804887909645"
const CLOSE_OFFSET = Vector2.new(832, 0)
const CLOSE_SIZE = Vector2.new(45, 47)
const STATUS_TEXT: { [Status]: string } = {
	Idle = "Save",
	Saving = "Saving...",
	Saved = "Saved!",
	Failed = "Try again",
}

const bio = source("")
const banner = source(1)
const showcase = source({ "", "", "" } :: { string })
const owned = source({} :: { string })
const status = source("Idle" :: Status)

local Module = {}

-- Cuts text to the bio length, counting characters rather than bytes.
local function trimBio(text: string): string
	const length = utf8.len(text)
	if not length or length <= ProfileSharedService.BIO_LENGTH then
		return if length then text else ""
	end
	return string.sub(text, 1, (utf8.offset(text, ProfileSharedService.BIO_LENGTH + 1) or 1) - 1)
end

--[[
	Opens the editor on what the player saved, with their brainrots to pick
	from, most valuable first.
]]
function Module.open()
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		const saved = data.Profile()
		bio(saved.Bio)
		banner(saved.BannerColor)
		showcase(table.clone(saved.Showcase))
		const keys = {}
		for key in data.Inventory().Stacks do
			if BrainrotCatalog.getEntry(key) then
				table.insert(keys, key)
			end
		end
		table.sort(keys, function(a: string, b: string)
			return (BrainrotCatalog.worth(a) or 0) > (BrainrotCatalog.worth(b) or 0)
		end)
		owned(keys)
		status("Idle")
		InterfaceClientService:OpenWindow(WINDOW_NAME)
	end)
end

local function text(props: { [any]: any }): TextLabel
	return DrawnParts.outlined(props)
end

local function label(value: string, y: number): TextLabel
	return text({
		Position = UDim2.fromOffset(PADDING, y),
		Size = UDim2.fromOffset(0, LABEL_HEIGHT),
		Text = value,
		TextSize = 22,
	})
end

-- A brainrot's picture filling its parent, or nothing for an empty key.
local function picture(key: () -> string): ImageLabel
	local function art(): (string, Vector2, Vector2)
		const entry = BrainrotCatalog.getEntry(key())
		if not entry then
			return "", Vector2.zero, Vector2.zero
		end
		return BrainrotCatalog.smallPicture(entry.Mutation, entry.Name)
	end
	return create("ImageLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = function()
			return (art())
		end,
		ImageRectOffset = function()
			return (select(2, art()))
		end,
		ImageRectSize = function()
			return (select(3, art()))
		end,
		Position = UDim2.fromScale(0.5, 0.5),
		ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(0.85, 0.85),
	}) :: ImageLabel
end

local function pick(key: string)
	const slots = table.clone(showcase())
	const at = table.find(slots, key)
	if at then
		slots[at] = ""
	else
		const free = table.find(slots, "")
		if not free then
			return
		end
		slots[free] = key
	end
	showcase(slots)
	status("Idle")
end

local function saveAsync()
	if status() == "Saving" then
		return
	end
	status("Saving")
	const ok = ProfileClientService:SaveAsync(bio(), banner(), showcase())
	status(if ok then "Saved" else "Failed")
	if ok then
		ProfileWindow.open(Players.LocalPlayer)
	end
end

function Module.build(): Instance
	const isOpen = InterfaceClientService:IsWindowOpen(WINDOW_NAME)
	local function readTitle(): string
		const value = Players.LocalPlayer:GetAttribute(TitleSharedService.EQUIPPED_ATTRIBUTE)
		return if typeof(value) == "string" then value else ""
	end
	const title = source(readTitle())
	cleanup(
		Players.LocalPlayer
			:GetAttributeChangedSignal(TitleSharedService.EQUIPPED_ATTRIBUTE)
			:Connect(function()
				title(readTitle())
			end)
	)

	local y = TITLE_HEIGHT + PADDING
	const bioY = y
	y += LABEL_HEIGHT + GAP + 48 + PADDING
	const bannerY = y
	y += LABEL_HEIGHT + GAP + SWATCH_SIZE + PADDING
	const titleY = y
	y += 48 + PADDING
	const showcaseY = y
	y += LABEL_HEIGHT + GAP + SLOT_SIZE + GAP
	const ownedY = y

	const swatches = {}
	for index, color in ProfileSharedService.BannerColors do
		table.insert(
			swatches,
			DrawnParts.button({
				LayoutOrder = index,
				Size = UDim2.fromOffset(SWATCH_SIZE, SWATCH_SIZE),
			}, {
				AutoButtonColor = false,
				BackgroundColor3 = color,
				BackgroundTransparency = 0,
			}, {
				{
					ClassName = "UICorner",
					Name = "UICorner",
					Properties = { CornerRadius = UDim.new(0, 12) },
					Children = {},
				},
				{
					ClassName = "UIStroke",
					Name = "UIStroke",
					Properties = {
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = function()
							return if banner() == index then GOLD else Color3.new(0, 0, 0)
						end,
						Thickness = function()
							return if banner() == index then 5 else 2
						end,
					},
					Children = {},
				},
			}, function()
				banner(index)
				status("Idle")
			end)
		)
	end

	return create("Frame")({
		Name = "EditProfileWindow",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOpen,
		ZIndex = 11,

		DrawnParts.panel({
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(34, 36, 48),
			ClipsDescendants = true,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(WIDTH, HEIGHT),
			create("UIScale")({
				Scale = InterfaceScreen.windowScale(WIDTH, Vector2.new(WIDTH, HEIGHT)),
			}),

			-- Title bar.
			create("Frame")({
				BackgroundColor3 = TITLE_COLOR,
				Size = UDim2.fromOffset(WIDTH, TITLE_HEIGHT),
				create("UICorner")({ CornerRadius = UDim.new(0, 16) }),
				text({
					Position = UDim2.fromOffset(PADDING + 10, 0),
					Size = UDim2.fromOffset(0, TITLE_HEIGHT),
					Text = "Edit Profile",
					TextSize = 40,
				}),
				DrawnParts.button({
					Position = UDim2.fromOffset(WIDTH - 82, 12),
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

			-- Bio.
			label("Bio", bioY),
			text({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromOffset(WIDTH - PADDING, bioY),
				Size = UDim2.fromOffset(0, LABEL_HEIGHT),
				Text = function()
					return `{utf8.len(bio()) or 0} / {ProfileSharedService.BIO_LENGTH}`
				end,
				TextColor3 = Color3.fromRGB(200, 200, 210),
				TextSize = 18,
			}),
			create("TextBox")({
				BackgroundColor3 = TILE_COLOR,
				ClearTextOnFocus = false,
				FontFace = DrawnParts.Font,
				PlaceholderColor3 = Color3.fromRGB(150, 150, 165),
				PlaceholderText = "Say something about yourself",
				Position = UDim2.fromOffset(PADDING, bioY + LABEL_HEIGHT + GAP),
				Size = UDim2.fromOffset(WIDTH - PADDING * 2, 48),
				Text = bio,
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = 22,
				TextXAlignment = Enum.TextXAlignment.Center,
				create("UICorner")({ CornerRadius = UDim.new(0, 12) }),
				create("UIStroke")({
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Color = Color3.new(1, 1, 1),
					Thickness = 2,
					Transparency = 0.6,
				}),
				changed("Text", function(value: string)
					const trimmed = trimBio(value)
					if trimmed ~= bio() then
						bio(trimmed)
						status("Idle")
					end
				end),
			}),

			-- Banner color.
			label("Banner color", bannerY),
			create("Frame")({
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(PADDING, bannerY + LABEL_HEIGHT + GAP),
				Size = UDim2.fromOffset(WIDTH - PADDING * 2, SWATCH_SIZE),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 12),
				}),
				swatches,
			}),

			-- Title, picked in the Titles window.
			label("Title", titleY + 11),
			DrawnParts.button(
				{
					Position = UDim2.fromOffset(PADDING + 80, titleY),
					Size = UDim2.fromOffset(WIDTH - PADDING * 2 - 80, 48),
				},
				{
					AutoButtonColor = false,
					BackgroundColor3 = TILE_COLOR,
					BackgroundTransparency = 0,
				},
				DrawnParts.labelFace(function()
					return if title() ~= "" then `{title()}  (change)` else "Pick a title"
				end, 22),
				function()
					InterfaceClientService:OpenWindow("Titles")
				end
			),

			-- Showcase slots, then the brainrots to fill them from.
			label("Showcase (tap a brainrot below)", showcaseY),
			create("Frame")({
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(PADDING, showcaseY + LABEL_HEIGHT + GAP),
				Size = UDim2.fromOffset(WIDTH - PADDING * 2, SLOT_SIZE),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 16),
				}),
				indexes(showcase, function(key: () -> string, index: number)
					return create("Frame")({
						BackgroundTransparency = 1,
						LayoutOrder = index,
						Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
						DrawnParts.button({
							Size = UDim2.fromScale(1, 1),
						}, {
							AutoButtonColor = false,
							BackgroundColor3 = TILE_COLOR,
							BackgroundTransparency = 0,
						}, {
							{
								ClassName = "UICorner",
								Name = "UICorner",
								Properties = { CornerRadius = UDim.new(0, 14) },
								Children = {},
							},
							{
								ClassName = "UIStroke",
								Name = "UIStroke",
								Properties = {
									ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
									Color = GOLD,
									Thickness = 3,
								},
								Children = {},
							},
						}, function()
							if key() ~= "" then
								pick(key())
							end
						end),
						picture(key),
						text({
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = UDim2.fromOffset(0, 40),
							Text = function()
								return if key() == "" then "Empty" else ""
							end,
							TextColor3 = Color3.fromRGB(170, 170, 185),
							TextSize = 20,
						}),
					})
				end),
			}),
			create("ScrollingFrame")({
				AutomaticCanvasSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				CanvasSize = UDim2.new(),
				Position = UDim2.fromOffset(PADDING, ownedY),
				ScrollBarThickness = 6,
				ScrollingDirection = Enum.ScrollingDirection.X,
				Size = UDim2.fromOffset(WIDTH - PADDING * 2, PICK_SIZE + 18),
				create("UIPadding")({
					PaddingLeft = UDim.new(0, 3),
					PaddingTop = UDim.new(0, 3),
				}),
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, GAP),
				}),
				indexes(owned, function(key: () -> string, index: number)
					local function isPicked(): boolean
						return table.find(showcase(), key()) ~= nil
					end
					return create("Frame")({
						BackgroundTransparency = 1,
						LayoutOrder = index,
						Size = UDim2.fromOffset(PICK_SIZE, PICK_SIZE),
						DrawnParts.button({
							Size = UDim2.fromScale(1, 1),
						}, {
							AutoButtonColor = false,
							BackgroundColor3 = function()
								return if isPicked() then Color3.fromRGB(90, 76, 30) else TILE_COLOR
							end,
							BackgroundTransparency = 0,
						}, {
							{
								ClassName = "UICorner",
								Name = "UICorner",
								Properties = { CornerRadius = UDim.new(0, 12) },
								Children = {},
							},
							{
								ClassName = "UIStroke",
								Name = "UIStroke",
								Properties = {
									ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
									Color = function()
										return if isPicked() then GOLD else Color3.new(1, 1, 1)
									end,
									Thickness = function()
										return if isPicked() then 4 else 2
									end,
									Transparency = function()
										return if isPicked() then 0 else 0.6
									end,
								},
								Children = {},
							},
						}, function()
							pick(key())
						end),
						picture(key),
					})
				end),
				text({
					Size = UDim2.fromOffset(0, PICK_SIZE),
					Text = function()
						return if #owned() == 0 then "Get brainrots to show them here" else ""
					end,
					TextColor3 = Color3.fromRGB(200, 200, 210),
					TextSize = 20,
					LayoutOrder = 10000,
				}),
			}),

			-- Save.
			DrawnParts.button(
				{
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.new(0.5, 0, 1, -PADDING),
					Size = UDim2.fromOffset(SAVE_SIZE.X, SAVE_SIZE.Y),
				},
				{
					AutoButtonColor = false,
					BackgroundColor3 = function()
						return if status() == "Failed" then RED else GREEN
					end,
					BackgroundTransparency = function()
						return if status() == "Saving" then 0.4 else 0
					end,
				},
				DrawnParts.labelFace(function()
					return STATUS_TEXT[status()]
				end, 28),
				function()
					task.spawn(saveAsync)
				end
			),
		}),
	})
end

return Module
