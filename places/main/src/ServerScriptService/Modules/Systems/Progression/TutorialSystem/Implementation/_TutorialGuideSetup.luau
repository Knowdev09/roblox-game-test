--!strict

--[[
	Follows what the player should do next in the tutorial, and draws a path of
	arrows to it.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const FactoryClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryClientService"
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
	anchor.Parent = workspace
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
	})
	const target = if guide.Target then findTarget(plot, floor, guide.Target) else nil
	goal = if target then target + Vector3.yAxis * TARGET_HEIGHT else nil
end

function Module:Start()
	task.spawn(function()
		FactoryClientService:WaitForFactoriesAsync()
		const data = DataClientService:WaitForDataAsync()
		if data.TutorialStep() >= TutorialSteps.Count then
			return
		end
		createPath()
		const drawing = RunService.PreRender:Connect(drawPath)
		while data.TutorialStep() < TutorialSteps.Count do
			check(data.TutorialStep() + 1, data)
			task.wait(CHECK_SECONDS)
		end
		drawing:Disconnect();
		(path.Parent :: Instance):Destroy()
		TutorialClientService:SetGuide(nil)
		TutorialClientService.Completed:Fire()
	end)
end

return Module
