--!strict

--[[
	The card that opens beside the player list when a player is clicked: who
	they are, their level, rebirths and cash earned, and a button to their
	profile. Reads the stats ProfileServerService puts on each player.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DrawnParts = require("./DrawnParts")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")

const cleanup = Vide.cleanup
const create = Vide.create
const effect = Vide.effect
const source = Vide.source

const WIDTH = 420
const PADDING = 16
const AVATAR_SIZE = 104
const STAT_ICON_SIZE = 44
const BUTTON_HEIGHT = 62
const LEVEL_IMAGE = "rbxassetid://84037083525596"
const REBIRTH_IMAGE = "rbxassetid://116488894039219"
const CASH_ICON_OFFSET = Vector2.new(0, 130)
const EDGE_COLOR = Color3.fromRGB(255, 190, 40)
const BUTTON_COLOR = Color3.fromRGB(90, 210, 40)
const CASH_COLOR = Color3.fromRGB(91, 230, 91)

local Module = {}

Module.Width = WIDTH
Module.Images = { LEVEL_IMAGE, REBIRTH_IMAGE }

export type Props = {
	-- The player shown, or nil while the card is closed.
	Target: () -> Player?,
	ViewProfile: (player: Player) -> (),
	Position: () -> UDim2,
}

function Module.build(props: Props): Frame
	-- Bumped when the shown player's stats change, so the text follows them.
	const statsVersion = source(0)
	effect(function()
		const player = props.Target()
		if player then
			cleanup(player.AttributeChanged:Connect(function()
				statsVersion(statsVersion() + 1)
			end))
		end
	end)
	local function stat(name: string): number
		statsVersion()
		const player = props.Target()
		const value = if player then player:GetAttribute(name) else nil
		return if typeof(value) == "number" then value else 0
	end
	local function statLine(order: number, image: ImageLabel, text: () -> string, color: Color3?)
		return DrawnParts.row(STAT_ICON_SIZE, order, {
			image,
			DrawnParts.outlined({
				Size = UDim2.fromOffset(0, STAT_ICON_SIZE),
				Text = text,
				TextColor3 = color,
				TextSize = 26,
				LayoutOrder = 2,
			}),
		})
	end

	return DrawnParts.panel({
		Name = "PlayerPopover",
		AnchorPoint = Vector2.new(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		EdgeColor = EDGE_COLOR,
		Position = props.Position,
		Size = UDim2.fromOffset(WIDTH, 0),
		Visible = function()
			return props.Target() ~= nil
		end,
		create("UIPadding")({
			PaddingBottom = UDim.new(0, PADDING),
			PaddingLeft = UDim.new(0, PADDING),
			PaddingRight = UDim.new(0, PADDING),
			PaddingTop = UDim.new(0, PADDING),
		}),
		create("UIListLayout")({
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 12),
		}),

		DrawnParts.row(AVATAR_SIZE, 1, {
			create("ImageLabel")({
				BackgroundColor3 = Color3.fromRGB(40, 70, 160),
				Image = function()
					const player = props.Target()
					return if player
						then `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
						else ""
				end,
				Size = UDim2.fromOffset(AVATAR_SIZE, AVATAR_SIZE),
				LayoutOrder = 1,
				create("UICorner")({ CornerRadius = UDim.new(0, 12) }),
			}),
			create("Frame")({
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(0, AVATAR_SIZE),
				LayoutOrder = 2,
				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
				DrawnParts.outlined({
					Size = UDim2.fromOffset(0, 36),
					Text = function()
						const player = props.Target()
						return if player then player.DisplayName else ""
					end,
					TextSize = 30,
					LayoutOrder = 1,
				}),
				DrawnParts.outlined({
					Size = UDim2.fromOffset(0, 24),
					Text = function()
						const player = props.Target()
						return if player then `@{player.Name}` else ""
					end,
					TextColor3 = Color3.fromRGB(210, 210, 220),
					TextSize = 20,
					LayoutOrder = 2,
				}),
			}),
		}),
		DrawnParts.row(STAT_ICON_SIZE, 2, {
			statLine(1, DrawnParts.icon(LEVEL_IMAGE, STAT_ICON_SIZE), function()
				return `Lv {stat("Level")}`
			end),
			statLine(2, DrawnParts.icon(REBIRTH_IMAGE, STAT_ICON_SIZE), function()
				return tostring(stat("Rebirths"))
			end),
			statLine(
				3,
				DrawnParts.icon(DrawnParts.Atlas, STAT_ICON_SIZE, CASH_ICON_OFFSET),
				function()
					return InterfaceFormat.formatCash(stat("TotalEarned"))
				end,
				CASH_COLOR
			),
		}),
		DrawnParts.button(
			{
				LayoutOrder = 3,
				Size = UDim2.fromOffset(WIDTH - PADDING * 2, BUTTON_HEIGHT),
			},
			{
				AutoButtonColor = false,
				BackgroundColor3 = BUTTON_COLOR,
				BackgroundTransparency = 0,
			},
			DrawnParts.labelFace("View Profile", 30),
			function()
				const player = props.Target()
				if player then
					props.ViewProfile(player)
				end
			end
		),
	})
end

return Module
