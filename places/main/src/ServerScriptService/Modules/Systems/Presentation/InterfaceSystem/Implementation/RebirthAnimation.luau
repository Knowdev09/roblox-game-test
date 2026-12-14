--!strict

--[[
	The full-screen rebirth animation: purple washes in, the rebirth number
	counts up, the screen goes black for the reset, then the game fades back.
	Only the visuals: the caller sets Play to start one, resets the world in
	OnBlack, and clears Play in Finished.
]]

const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

const RebirthAnimationLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/RebirthAnimation")

const cleanup = Vide.cleanup
const create = Vide.create
const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source

export type Play = {
	-- Rebirths before and after.
	From: number,
	To: number,
	-- Called once, while the screen is fully black.
	OnBlack: (() -> ())?,
}

export type Props = {
	Play: () -> Play?,
	Finished: () -> (),
}

export type Frame = {
	-- All 0 to 1.
	Shade: number,
	Black: number,
	-- The size of the icon, title and number.
	Scale: number,
	Count: number,
	-- Extra size of the number, for a moment after it lands.
	Pop: number,
}

const SHADE_SECONDS = 0.4
const COUNT_START = 0.9
const COUNT_END = 1.7
const FADE_START = 3
const BLACK_START = 3.45
const BLACK_END = 3.85
const REVEAL_SECONDS = 0.6

const RAYS_SPEED = 25
const COUNT_POP = 0.35
-- TextSize stops at 100; a UIScale makes the number this much larger.
const COUNT_SCALE = 2.3
const COUNT_STROKE = 6
const BLEED = 120
const FULL_SCREEN = {
	Position = UDim2.fromOffset(-BLEED, -BLEED),
	Size = UDim2.new(1, 2 * BLEED, 1, 2 * BLEED),
}
const LONGEST_STEP = 1 / 20
const DESIGN_WIDTH = 1000

local Module = {}

Module.Seconds = BLACK_END + REVEAL_SECONDS
Module.BlackAt = BLACK_START

local function share(seconds: number, from: number, to: number): number
	return math.clamp((seconds - from) / (to - from), 0, 1)
end

--[[
	What the animation looks like a moment after it starts, so it can be
	checked without playing it.
]]
function Module.frameAt(seconds: number, from: number, to: number): Frame
	const isRevealing = seconds >= BLACK_END
	const black = if isRevealing
		then 1 - share(seconds, BLACK_END, Module.Seconds)
		else share(seconds, FADE_START, BLACK_START)
	const grow = share(seconds, SHADE_SECONDS / 2, COUNT_START)
	const counted = 1 - (1 - share(seconds, COUNT_START, COUNT_END)) ^ 2
	return {
		Shade = if seconds >= BLACK_START then 0 else share(seconds, 0, SHADE_SECONDS),
		Black = black,
		-- Overshoots a little before it settles at 1.
		Scale = if seconds >= BLACK_START
			then 0
			else 1 + 2.7 * (grow - 1) ^ 3 + 1.7 * (grow - 1) ^ 2,
		Count = from + math.floor((to - from) * counted),
		Pop = if seconds < COUNT_END then 0 else math.exp(-7 * (seconds - COUNT_END)),
	}
end

function Module.screen(props: Props, displayOrder: number): Instance
	const isReducedMotion = GuiService.ReducedMotionEnabled
	const clock = source(0)
	local wasBlack = false

	effect(function()
		props.Play()
		clock(0)
		wasBlack = false
	end)
	cleanup(RunService.PreRender:Connect(function(deltaTime: number)
		const play = props.Play()
		if not play then
			return
		end
		clock(clock() + math.min(deltaTime, LONGEST_STEP))
		if clock() >= BLACK_START and not wasBlack then
			wasBlack = true
			if play.OnBlack then
				-- The reset may yield or fail; the fade back must still play.
				task.spawn(play.OnBlack)
			end
		elseif clock() >= Module.Seconds then
			props.Finished()
		end
	end))

	const frame = derive(function()
		const play = props.Play()
		return if play then Module.frameAt(clock(), play.From, play.To) else Module.frameAt(0, 0, 0)
	end)

	return InterfaceLayout.screen({
		Layout = RebirthAnimationLayout :: any,
		Visible = function()
			return props.Play() ~= nil
		end,
		DisplayOrder = displayOrder,
		Bindings = {
			Shade = {
				Active = true,
				Position = FULL_SCREEN.Position,
				Size = FULL_SCREEN.Size,
				BackgroundTransparency = function()
					return 1 - frame().Shade
				end,
			},
			Center = {
				Visible = function()
					return frame().Scale > 0.01 and frame().Shade > 0
				end,
			},
			["Center/UIScale"] = {
				Scale = function()
					const fit = math.min(
						InterfaceScreen.viewport().Y / 1080,
						InterfaceScreen.viewport().X / DESIGN_WIDTH
					)
					return fit * (if isReducedMotion then 1 else math.max(frame().Scale, 0))
				end,
			},
			["Center/Rays"] = {
				Rotation = function()
					return if isReducedMotion then 0 else clock() * RAYS_SPEED
				end,
			},
			["Center/Count"] = {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(DESIGN_WIDTH / 2, 520),
				Size = UDim2.fromOffset(DESIGN_WIDTH / COUNT_SCALE, 120),
				Text = function()
					return tostring(frame().Count)
				end,
				create("UIScale")({
					Scale = function()
						const pop = if isReducedMotion then 0 else COUNT_POP * frame().Pop
						return COUNT_SCALE * (1 + pop)
					end,
				}),
			},
			["Center/Count/UIStroke"] = { Thickness = COUNT_STROKE },
			Black = {
				Position = FULL_SCREEN.Position,
				Size = FULL_SCREEN.Size,
				Visible = true,
				BackgroundTransparency = function()
					return 1 - frame().Black
				end,
			},
		},
	})
end

return Module
