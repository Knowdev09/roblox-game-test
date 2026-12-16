--!strict

--[[
	The card that opens beside the player list when a player is clicked: who
	they are, their level, rebirths and cash earned, and a button to their
	profile. Reads the stats ProfileServerService puts on each player.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const PlayerPopoverLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/PlayerPopover")

const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const Motion = require("../SystemPackage/Motion")

const cleanup = Vide.cleanup
const effect = Vide.effect
const source = Vide.source

const CARD = "PlayerPopover/Card"

local Module = {}

-- The design pulses View Profile once, 0.8 s after the card opens.
const VIEW_PULSE_SIZE = 1.05
const VIEW_PULSE_START = 0.8

const card = InterfaceLayout.find(PlayerPopoverLayout :: any, CARD) :: InterfaceLayout.Node

export type Props = {
	-- The player shown, or nil while the card is closed.
	Target: () -> Player?,
	ViewProfile: (player: Player) -> (),
	Position: () -> UDim2,
}

function Module.build(props: Props): Instance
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

	const isShown = function()
		return props.Target() ~= nil
	end
	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Name = "PlayerPopover",
			AnchorPoint = Vector2.new(1, 0),
			Position = props.Position,
			Visible = isShown,
		},
		Avatar = {
			Image = function()
				const player = props.Target()
				return if player
					then `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`
					else ""
			end,
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
		},
		DisplayName = {
			Text = function()
				const player = props.Target()
				return if player then player.DisplayName else ""
			end,
		},
		Username = {
			Text = function()
				const player = props.Target()
				return if player then `@{player.Name}` else ""
			end,
		},
		["Stats/Level/Value"] = {
			Text = function()
				return `Lv {stat("Level")}`
			end,
		},
		["Stats/Rebirths/Value"] = {
			Text = function()
				return tostring(stat("Rebirths"))
			end,
		},
		["Stats/Cash/Value"] = {
			Text = function()
				return InterfaceFormat.formatCash(stat("TotalEarned"))
			end,
		},
		["ViewProfile/Button"] = {
			Activated = function()
				const player = props.Target()
				if player then
					props.ViewProfile(player)
				end
			end,
		},
	}
	Motion.scaleAt(
		bindings,
		card,
		"ViewProfile",
		Motion.pulse(isShown, VIEW_PULSE_SIZE, VIEW_PULSE_START)
	)
	return InterfaceLayout.render(card, bindings)
end

return Module
