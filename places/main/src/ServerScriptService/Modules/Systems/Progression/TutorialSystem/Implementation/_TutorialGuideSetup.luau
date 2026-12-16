--!strict

--[[
	Follows what the player should do next in the tutorial and marks it the
	way the design asks: a path of arrows to the goal, a gold ring on the
	ground around it, and a bouncing marker with a pointing hand above it.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
)
const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)
const FactoryLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryLayout"
)
const PlotSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotSharedService"
)

const TutorialClientService = require("../SystemPackage/TutorialClientService")
const TutorialSteps = require("./TutorialSteps")

const CHECK_SECONDS = 0.2
-- The intro: the camera starts high over the map looking down at the
-- player and drops toward them in steps, holding between each, then settles
-- behind them. Heights in studs over the player, by step.
const INTRO_HEIGHTS = { 420, 160, 55 }
const INTRO_START_TILT = 0.12
const INTRO_STEP_SECONDS = 0.7
const INTRO_HOLD_SECONDS = 0.45
const INTRO_SETTLE_SECONDS = 0.9
-- Where the camera ends: behind and above the head, as the default camera.
const INTRO_END_OFFSET = Vector3.new(0, 6, 14)
-- A strip of chevrons drawn for the guide.
const ARROW_TEXTURE = "rbxassetid://135711005104494"
const ARROW_COLOR = Color3.fromRGB(90, 255, 90)
const ARROW_WIDTH = 2.2
const ARROW_LENGTH = 3.2
-- Negative runs toward the target, as on the conveyors.
const ARROW_SPEED = -1.5
-- The path lies just above the ground, from the player's feet.
const FEET_OFFSET = -2.7
const TARGET_HEIGHT = 0.4
-- G's goal art (Asset Registry A1 to A3).
const RING_IMAGE = "rbxassetid://126634103232360"
const MARKER_IMAGE = "rbxassetid://117934195030226"
const HAND_IMAGE = "rbxassetid://107175696089210"
const RING_SIZE = 7
-- Degrees a second.
const RING_SPIN = 30
-- Studs: the marker's size, its height over the goal, and its bounce.
const MARKER_SIZE = Vector2.new(2.6, 5.2)
const MARKER_HEIGHT = 4
const BOUNCE_HEIGHT = 0.6
-- Bounces a second.
const BOUNCE_RATE = 1.4
const SPOTS: { [string]: Vector3 } = {
	Elevator = FactoryLayout.ElevatorCabin,
	Toolbox = FactoryLayout.Toolbox,
	Assembly = FactoryLayout.Assembly,
	Belt = FactoryLayout.BeltStart,
	Manager = FactoryLayout.Manager,
}

local Module = {}

local startPoint: Attachment
local endPoint: Attachment
local path: Beam
local ring: Part
local marker: BillboardGui
-- Where the path leads, or nil for no path.
local goal: Vector3? = nil

local function createPath()
	const anchor = Instance.new("Part")
	anchor.Name = "TutorialTarget"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	startPoint = Instance.new("Attachment")
	startPoint.Parent = anchor
	endPoint = Instance.new("Attachment")
	endPoint.Parent = anchor
	path = Instance.new("Beam")
	path.Attachment0 = startPoint
	path.Attachment1 = endPoint
	path.Color = ColorSequence.new(ARROW_COLOR)
	path.Enabled = false
	path.LightInfluence = 0
	path.Segments = 1
	path.Texture = ARROW_TEXTURE
	path.TextureLength = ARROW_LENGTH
	path.TextureMode = Enum.TextureMode.Static
	path.TextureSpeed = ARROW_SPEED
	path.Transparency = NumberSequence.new(0)
	path.Width0 = ARROW_WIDTH
	path.Width1 = ARROW_WIDTH
	path.Parent = anchor

	ring = Instance.new("Part")
	ring.Name = "GoalRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Size = Vector3.new(RING_SIZE, 0.05, RING_SIZE)
	ring.Transparency = 1
	const decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = RING_IMAGE
	decal.Parent = ring
	ring.Parent = anchor

	marker = Instance.new("BillboardGui")
	marker.Name = "GoalMarker"
	marker.Adornee = ring
	marker.AlwaysOnTop = true
	marker.Enabled = false
	marker.LightInfluence = 0
	marker.Size = UDim2.fromScale(MARKER_SIZE.X, MARKER_SIZE.Y)
	-- The hand sits on top and points down at the marker, which points at
	-- the ring.
	for index, image in { HAND_IMAGE, MARKER_IMAGE } do
		const label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Image = image
		label.Position = UDim2.fromScale(0, (index - 1) / 2)
		label.ScaleType = Enum.ScaleType.Fit
		label.Size = UDim2.fromScale(1, 0.5)
		label.Parent = marker
	end
	marker.Parent = anchor
	anchor.Parent = workspace
end

-- Puts the ring and the bouncing marker on the goal.
local function drawMarker()
	marker.Enabled = goal ~= nil
	if not goal then
		ring.Position = Vector3.new(0, -1000, 0)
		return
	end
	const now = os.clock()
	ring.CFrame = CFrame.new(goal - Vector3.yAxis * (TARGET_HEIGHT - 0.05))
		* CFrame.Angles(0, math.rad(now * RING_SPIN), 0)
	const bounce = math.abs(math.sin(now * BOUNCE_RATE * math.pi)) * BOUNCE_HEIGHT
	marker.StudsOffsetWorldSpace = Vector3.new(0, MARKER_HEIGHT + MARKER_SIZE.Y / 2 + bounce, 0)
end

-- Lays the path from the player's feet to the goal.
local function drawPath()
	const character = Players.LocalPlayer.Character
	const root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	const from = if root and root:IsA("BasePart")
		then root.Position + Vector3.yAxis * FEET_OFFSET
		else nil
	const offset = if goal and from then goal - from else Vector3.zero
	path.Enabled = offset.Magnitude > ARROW_LENGTH
	if not path.Enabled or not goal or not from then
		return
	end
	-- A beam runs along X and is as wide as Y, so Y level lays it flat.
	const along = offset.Unit
	const across = -along:Cross(Vector3.yAxis)
	const side = if across.Magnitude > 0.01 then across.Unit else Vector3.zAxis
	startPoint.WorldCFrame = CFrame.fromMatrix(from, along, side)
	endPoint.WorldCFrame = CFrame.fromMatrix(goal, along, side)
end

-- Where a guide's target is, or nil while it isn't there.
local function findTarget(plot: Model, floor: number, target: string): Vector3?
	const factory = plot:FindFirstChild("Factory")
	if target == "StartButton" then
		const button = if factory then factory:FindFirstChild("StartButton") else nil
		const pad = if button then button:FindFirstChild("Pad") else nil
		return if pad and pad:IsA("BasePart") then pad.Position else plot:GetPivot().Position
	end
	const desk = tonumber(string.match(target, "^Desk(%d)$"))
	const spot = if desk then FactoryLayout.deskSpot(desk) else SPOTS[target]
	if spot then
		return plot:GetPivot() * (spot + FactoryLayout.floorOffset(floor))
	end
	const model = if factory then factory:FindFirstChild(`Floor{floor}`) else nil
	const buttons = if model then model:FindFirstChild("Buttons") else nil
	const button = if buttons then buttons:FindFirstChild(target) else nil
	const pad = if button then button:FindFirstChild("Pad") else nil
	return if pad and pad:IsA("BasePart") then pad.Position else nil
end

local function readView(state: Folder, floor: number, data: any): TutorialSteps.View
	const config = state:FindFirstChild(`Floor{floor}`)
	const desks = {}
	const hired: { [string]: boolean } = {}
	for index = 1, FactoryClientService.DeskCount do
		desks[index] = if config then config:GetAttribute(`Desk{index}`) :: string else "Empty"
		hired[`Worker{index}`] = config ~= nil and config:GetAttribute(`Worker{index}`) == true
	end
	hired.Carrier = config ~= nil and config:GetAttribute("Carrier") == true
	const finished = if config then config:GetAttribute("Finished") else nil
	return {
		Floor = floor,
		Cash = data.Coins(),
		TotalEarned = data.TotalEarned(),
		Carried = Players.LocalPlayer:GetAttribute(FactoryClientService.CarryAttribute) :: string?,
		Desks = desks,
		HasFinished = finished ~= nil and finished ~= "",
		Hired = hired,
	}
end

const isIntroPlaying = Vide.source(false)

local function tweenCamera(camera: Camera, target: CFrame, seconds: number)
	const tween = TweenService:Create(
		camera,
		TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut),
		{ CFrame = target }
	)
	tween:Play()
	tween.Completed:Wait()
end

--[[
	Flies the camera down from above the map to the player, with the HUD
	hidden. Yields until it lands.
]]
local function playIntroAsync()
	const character = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
	const root = character:WaitForChild("HumanoidRootPart") :: BasePart
	const camera = workspace.CurrentCamera
	isIntroPlaying(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local function above(height: number): CFrame
		const focus = root.Position
		-- A slight tilt keeps lookAt away from straight down, where it flips.
		return CFrame.lookAt(focus + Vector3.new(0, height, height * INTRO_START_TILT), focus)
	end
	camera.CFrame = above(INTRO_HEIGHTS[1])
	task.wait(INTRO_HOLD_SECONDS)
	for index = 2, #INTRO_HEIGHTS do
		tweenCamera(camera, above(INTRO_HEIGHTS[index]), INTRO_STEP_SECONDS)
		task.wait(INTRO_HOLD_SECONDS)
	end
	const behind = root.CFrame:PointToWorldSpace(INTRO_END_OFFSET)
	tweenCamera(camera, CFrame.lookAt(behind, root.Position), INTRO_SETTLE_SECONDS)
	camera.CameraType = Enum.CameraType.Custom
	isIntroPlaying(false)
end

-- Shows the step the player is on.
local function check(step: number, data: any)
	const player = Players.LocalPlayer
	const plot = PlotSharedService:GetPlot(player)
	const state = FactoryClientService:GetOwnState()
	const character = player.Character
	const root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not plot or not state or not root or not root:IsA("BasePart") then
		goal = nil
		return
	end
	const floor = FactoryLayout.floorAt(plot:GetPivot():PointToObjectSpace(root.Position).Y)
	const guide = TutorialSteps.getGuide(step, readView(state, floor, data))
	TutorialClientService:SetGuide({
		Step = step,
		StepCount = TutorialSteps.Count,
		Text = guide.Text,
		Progress = guide.Progress,
		IsWaiting = guide.Target == nil,
	})
	InterfaceClientService:SetHudFocus(TutorialSteps.hudParts(step))
	const target = if guide.Target then findTarget(plot, floor, guide.Target) else nil
	goal = if target then target + Vector3.yAxis * TARGET_HEIGHT else nil
end

function Module:Init()
	InterfaceClientService:AddCover(isIntroPlaying)
end

function Module:Start()
	task.spawn(function()
		FactoryClientService:WaitForFactoriesAsync()
		const data = DataClientService:WaitForDataAsync()
		if data.TutorialStep() >= TutorialSteps.Count then
			return
		end
		InterfaceClientService:WaitForLoadingAsync()
		-- Every join until the tutorial is done, so a player who left midway
		-- sees where they are again.
		playIntroAsync()
		createPath()
		const drawing = RunService.PreRender:Connect(function()
			drawPath()
			drawMarker()
		end)
		while data.TutorialStep() < TutorialSteps.Count do
			check(data.TutorialStep() + 1, data)
			task.wait(CHECK_SECONDS)
		end
		drawing:Disconnect();
		(path.Parent :: Instance):Destroy()
		TutorialClientService:SetGuide(nil)
		InterfaceClientService:SetHudFocus(nil)
		TutorialClientService.Completed:Fire()
	end)
end

return Module
