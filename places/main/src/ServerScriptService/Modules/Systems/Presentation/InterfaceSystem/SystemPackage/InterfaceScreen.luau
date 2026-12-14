--!strict

const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const source = Vide.source

const FALLBACK_VIEWPORT = Vector2.new(1920, 1080)
-- Designs are drawn for a 1080 pixel tall screen.
const REFERENCE_HEIGHT = 1080
-- A window's square main frame fills 80% of the screen height (UI rule 5).
const WINDOW_HEIGHT_SHARE = 0.8
const WINDOW_WIDTH_SHARE = 0.95
-- Phones: 80% leaves text too small to read there, so a window fills nearly
-- the whole height. Small popups stop growing at the second share.
const SHORT_SCREEN_HEIGHT = 600
const SHORT_WINDOW_HEIGHT_SHARE = 0.94
const SHORT_MAIN_HEIGHT_SHARE = 1.15
-- Narrower than this (most tablets, upright phones), a window reaches the HUD
-- columns.
const NARROW_ASPECT = 1.5
-- Below this, HUD buttons get too small to press on a phone.
const MINIMUM_PART_SCALE = 0.55
-- Roblox reserves this much at the top until the engine reports its own.
const FALLBACK_TOPBAR_HEIGHT = 58
const MAXIMUM_PART_SCALE = 3

local Module = {}

const viewport = source(FALLBACK_VIEWPORT)
const topbarHeight = source(FALLBACK_TOPBAR_HEIGHT)
local viewportConnection: RBXScriptConnection? = nil

local function refresh()
	const camera = workspace.CurrentCamera
	-- ViewportSize can read (1, 1) before the first frame.
	if camera and camera.ViewportSize.X > 1 and camera.ViewportSize.Y > 1 then
		viewport(camera.ViewportSize)
	end
end

local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
	end
	const camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
	end
	refresh()
end

--[[
	The screen size in real pixels. Read it inside a binding to follow it.
]]
function Module.viewport(): Vector2
	return viewport()
end

--[[
	The height of Roblox's top bar in real pixels, which can change. Read it
	inside a binding to follow it.
]]
function Module.topbarHeight(): number
	return topbarHeight()
end

--[[
	Sets the screen size by hand, for story previews, where the screen is
	the preview frame rather than the camera.
]]
function Module.setViewport(size: Vector2)
	viewport(size)
end

--[[
	True on phones, where a window fills nearly the whole height. Read it
	inside a binding to follow it.
]]
function Module.isShort(): boolean
	return viewport().Y < SHORT_SCREEN_HEIGHT
end

--[[
	True where a window and the HUD do not fit beside each other. Read it
	inside a binding to follow it.
]]
function Module.isCramped(): boolean
	const size = viewport()
	return Module.isShort() or size.X < size.Y * NARROW_ASPECT
end

--[[
	A binding for the UIScale of a window's main frame, so the square fills
	80% of the screen height without running off a narrow screen. On phones
	what the frame holds, of contentSize, fills the height instead.
]]
function Module.windowScale(designSize: number, contentSize: Vector2): () -> number
	return function()
		const size = viewport()
		if Module.isShort() then
			return math.min(
				size.Y * SHORT_WINDOW_HEIGHT_SHARE / contentSize.Y,
				size.Y * SHORT_MAIN_HEIGHT_SHARE / designSize,
				size.X * WINDOW_WIDTH_SHARE / contentSize.X
			)
		end
		return math.min(size.Y * WINDOW_HEIGHT_SHARE, size.X * WINDOW_WIDTH_SHARE) / designSize
	end
end

--[[
	The UIScale for each part of a full-screen UI (the HUD, toasts, the
	tutorial box), which is drawn for a 1080 pixel tall screen.
]]
function Module.partScale(): number
	return math.clamp(viewport().Y / REFERENCE_HEIGHT, MINIMUM_PART_SCALE, MAXIMUM_PART_SCALE)
end

if RunService:IsRunning() then
	watchCamera()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	local function refreshTopbar()
		if GuiService.TopbarInset.Height > 0 then
			topbarHeight(GuiService.TopbarInset.Height)
		end
	end
	refreshTopbar()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(refreshTopbar)
else
	refresh()
end

return Module
