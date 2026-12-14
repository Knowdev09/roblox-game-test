--!strict

--[[
	The loading screen: the penguin hops over three ice floes until the game
	is ready, at least once from left to right, dabs, and snow rises over the screen and drops away to show the
	game. Skipping goes straight to the snow. Whoever mounts it decides when
	the game is ready and when the screen goes.
]]

const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const LoadingAnimation = require("./LoadingAnimation")

const LoadingLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Loading")

const cleanup = Vide.cleanup
const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source
const spring = Vide.spring
const untrack = Vide.untrack

type Node = InterfaceLayout.Node

export type Props = {
	IsLoaded: () -> boolean,
	-- Turning false plays the closing animation.
	IsShown: () -> boolean,
	Skip: () -> (),
	-- Runs once the game is loaded and the penguin has dabbed.
	Finished: () -> (),
}

const LOADING_STATUS = "Loading your factory..."
const LOADED_STATUS = "Ready!"
-- Share of the bar filled while data loads.
const LOADING_SHARE = 0.6

const DESIGN_HEIGHT = 1080
-- The narrowest the stage and the logo can be drawn at full size.
const STAGE_WIDTH = 1160
const LOGO_WIDTH = 940
-- The horizon's distance below the middle of the design.
const HORIZON = 220
const STAGE_OFFSET = 80
const HILLS_HEIGHT = 200
const EDGE_HEIGHT = 160
const EDGE_OVERLAP = 10
const PENGUIN_SIZE = 300
const LOOKS = { "Stand", "Jump", "Dab" }
const PUFF_SECONDS = 0.3

-- Full-screen colors reach this far past the safe area, behind the notch.
const BLEED = 120
const BLEED_SIZE = UDim2.new(1, 2 * BLEED, 1, 2 * BLEED)
const BLEED_POSITION = UDim2.fromOffset(-BLEED, -BLEED)

-- The snow rises, hides the swap to the game, and drops away.
const COVER_SECONDS = 0.45
const COVERED_SECONDS = 0.12
const REVEAL_SECONDS = 0.5
const CLOSE_SECONDS = COVER_SECONDS + COVERED_SECONDS + REVEAL_SECONDS
-- Loading drops frames; a long one must not skip half a jump.
const LONGEST_STEP = 1 / 20

local Module = {}

-- 0 clear, 1 fully covered, for a moment of the closing animation.
local function coverAt(seconds: number): number
	if seconds < COVER_SECONDS then
		return 1 - (1 - seconds / COVER_SECONDS) ^ 2
	end
	const share = (seconds - COVER_SECONDS - COVERED_SECONDS) / REVEAL_SECONDS
	return 1 - math.clamp(share, 0, 1) ^ 2
end

function Module.screen(props: Props, displayOrder: number): Instance
	const layout = LoadingLayout :: any
	local function design(path: string): { [string]: any }
		return (InterfaceLayout.find(layout, path) :: Node).Properties
	end
	const fill = design("Bottom/Progress/Fill")
	const fullWidth = (design("Bottom/Progress/Track").Size :: UDim2).X.Offset
		- 2 * (fill.Position :: UDim2).X.Offset
	const fillHeight = (fill.Size :: UDim2).Y.Offset
	const shadowSize = design("Stage/Shadow").Size :: UDim2
	const puffSize = design("Stage/Puff").Size :: UDim2

	const isReducedMotion = GuiService.ReducedMotionEnabled
	const clock = source(0)
	const readyAt = source(nil :: number?)
	const closedAt = source(nil :: number?)
	effect(function()
		if props.IsLoaded() and not untrack(readyAt) then
			readyAt(untrack(clock))
		end
	end)
	effect(function()
		if not props.IsShown() and not untrack(closedAt) then
			closedAt(untrack(clock))
		end
	end)

	local function closing(): number
		const at = closedAt()
		return if at then clock() - at else -1
	end
	const isOver = derive(function()
		return closing() >= CLOSE_SECONDS
	end)
	-- The game shows behind the snow from here on.
	const isSceneVisible = derive(function()
		return closing() < COVER_SECONDS
	end)

	const connection = RunService.PreRender:Connect(function(deltaTime: number)
		-- Roblox's own loading screen can still cover the first jump.
		if isOver() or not game:IsLoaded() then
			return
		end
		clock(clock() + math.min(deltaTime, LONGEST_STEP))
		const at = readyAt()
		if at and not closedAt() then
			const dabAt = if isReducedMotion then at else LoadingAnimation.dabAt(at)
			if clock() >= dabAt + LoadingAnimation.DabSeconds then
				props.Finished()
			end
		end
	end)
	cleanup(connection)

	const pose = derive(function()
		return if isReducedMotion
			then LoadingAnimation.stillPose(props.IsLoaded())
			else LoadingAnimation.pose(clock(), readyAt())
	end)
	-- The bar fills with the dab, so it never says ready while the penguin
	-- still has jumps to make.
	const isReady = derive(function()
		return pose().Look == "Dab"
	end)
	const fillWidth = spring(function()
		return if isReady() then fullWidth else fullWidth * LOADING_SHARE
	end, 0.4)

	-- The scene shrinks with the whole screen, below the HUD's smallest size,
	-- so all three floes fit on a phone.
	local function sceneScale(): number
		const size = InterfaceScreen.viewport()
		return math.min(size.Y / DESIGN_HEIGHT, size.X / STAGE_WIDTH)
	end
	local function textScale(): number
		return math.min(InterfaceScreen.partScale(), InterfaceScreen.viewport().X / LOGO_WIDTH)
	end
	local function horizon(): UDim2
		return UDim2.new(0, 0, 0.5, HORIZON * sceneScale())
	end

	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Visible = function()
				return not isOver()
			end,
		},
		Background = {
			Active = true,
			Position = BLEED_POSITION,
			Size = BLEED_SIZE,
			Visible = isSceneVisible,
		},
		Hills = {
			Position = horizon,
			Size = function()
				return UDim2.new(1, 0, 0, HILLS_HEIGHT * sceneScale())
			end,
			Visible = isSceneVisible,
		},
		Sea = {
			AnchorPoint = Vector2.zero,
			Position = function()
				return horizon() - UDim2.fromOffset(BLEED, 0)
			end,
			Size = function()
				return UDim2.new(1, 2 * BLEED, 0.5, BLEED - HORIZON * sceneScale())
			end,
			Visible = isSceneVisible,
		},
		Stage = {
			Position = function()
				return UDim2.new(0.5, 0, 0.5, STAGE_OFFSET * sceneScale())
			end,
			Visible = isSceneVisible,
		},
		["Stage/UIScale"] = { Scale = sceneScale },
		["Stage/Penguin"] = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function()
				return UDim2.fromOffset(pose().X, pose().Y)
			end,
			Rotation = function()
				return pose().Rotation
			end,
			Size = function()
				const stretch = pose().Stretch
				return UDim2.fromOffset(PENGUIN_SIZE * (2 - stretch), PENGUIN_SIZE * stretch)
			end,
		},
		["Stage/Shadow"] = {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(pose().X, pose().GroundY - 4)
			end,
			Size = function()
				const share = 1 - 0.45 * pose().Height
				return UDim2.fromOffset(shadowSize.X.Offset * share, shadowSize.Y.Offset * share)
			end,
			ImageTransparency = function()
				return 0.6 * pose().Height
			end,
		},
		["Stage/Puff"] = {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function()
				return UDim2.fromOffset(pose().LandedX, pose().LandedY + 12)
			end,
			Size = function()
				const share = 0.6 + 0.8 * math.min(pose().SinceLanding / PUFF_SECONDS, 1)
				return UDim2.fromOffset(puffSize.X.Offset * share, puffSize.Y.Offset * share)
			end,
			ImageTransparency = function()
				return math.clamp(pose().SinceLanding / PUFF_SECONDS, 0, 1)
			end,
			Visible = function()
				return pose().SinceLanding < PUFF_SECONDS
			end,
		},
		Center = {
			Position = function()
				return UDim2.new(0.5, 0, 0, 56 * sceneScale())
			end,
			Visible = isSceneVisible,
		},
		["Center/UIScale"] = { Scale = textScale },
		Bottom = {
			Position = function()
				const size = InterfaceScreen.viewport()
				-- Above the Skip button on a screen too narrow for both.
				const gap = if size.X < size.Y then 110 else 34
				return UDim2.new(0.5, 0, 1, -gap * InterfaceScreen.partScale())
			end,
			Visible = isSceneVisible,
		},
		["Bottom/UIScale"] = { Scale = textScale },
		["Bottom/Progress/Fill"] = {
			Size = function()
				return UDim2.fromOffset(fillWidth(), fillHeight)
			end,
		},
		["Bottom/Status"] = {
			Text = function()
				return if isReady() then LOADED_STATUS else LOADING_STATUS
			end,
		},
		Skip = { Visible = isSceneVisible },
		["Skip/Button"] = { Activated = props.Skip },
		Wipe = {
			Position = function()
				if isReducedMotion then
					return UDim2.new()
				end
				const clear = 1 - coverAt(math.max(closing(), 0))
				return UDim2.new(0, 0, clear, (EDGE_HEIGHT + BLEED) * clear)
			end,
			Visible = function()
				return closing() >= 0
			end,
		},
		["Wipe/Edge"] = {
			-- Above the screen while the snow covers it, notch included.
			Position = UDim2.fromOffset(-BLEED, -BLEED - EDGE_HEIGHT + EDGE_OVERLAP),
			Size = UDim2.new(1, 2 * BLEED, 0, EDGE_HEIGHT),
			Visible = not isReducedMotion,
		},
		["Wipe/Snow"] = {
			Position = BLEED_POSITION,
			Size = BLEED_SIZE,
			-- With motion turned down the snow fades instead of moving.
			BackgroundTransparency = function()
				return if isReducedMotion then 1 - coverAt(math.max(closing(), 0)) else 0
			end,
		},
	}
	for _, look in LOOKS do
		bindings[`Stage/Penguin/{look}`] = {
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return pose().Look == look
			end,
		}
	end
	for index = 1, 3 do
		const place = design(`Stage/Ice{index}`).Position :: UDim2
		bindings[`Stage/Ice{index}`] = {
			Position = function()
				return place + UDim2.fromOffset(0, pose().Dips[index])
			end,
		}
	end

	return InterfaceLayout.screen({
		Layout = layout,
		DisplayOrder = displayOrder,
		Bindings = bindings,
	})
end

return Module
