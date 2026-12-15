--!strict

--[[
	Turns each arrow lane on the middle road into a conveyor that carries
	players the way its arrows point, from Attachment0 to Attachment1.
]]

const RunService = game:GetService("RunService")

const LANE_BEAM_NAME = "LaneArrows"
const BELT_SPEED = 24
const BELT_THICKNESS = 0.2
-- The chevrons point toward Attachment1, and a negative speed scrolls that way
const ARROW_SCROLL_SPEED = -0.5
const SURFACE_PROBE_HEIGHT = 20

local Module = {}

local function findSurface(position: Vector3, ignore: { Instance }): number?
	const params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	const hit = workspace:Raycast(
		position + Vector3.yAxis * SURFACE_PROBE_HEIGHT,
		Vector3.yAxis * -SURFACE_PROBE_HEIGHT * 2,
		params
	)
	return if hit then hit.Position.Y else nil
end

local function buildBelt(beam: Beam, folder: Folder)
	const from = beam.Attachment0
	const to = beam.Attachment1
	if not from or not to then
		return
	end
	beam.TextureSpeed = ARROW_SCROLL_SPEED

	const start = from.WorldPosition
	const finish = to.WorldPosition
	const middle = (start + finish) / 2
	const surface = findSurface(middle, { folder, beam.Parent :: Instance })
	if not surface then
		return
	end
	const flatStart = Vector3.new(start.X, surface, start.Z)
	const flatFinish = Vector3.new(finish.X, surface, finish.Z)
	const direction = (flatFinish - flatStart).Unit
	const center = (flatStart + flatFinish) / 2 + Vector3.yAxis * (BELT_THICKNESS / 2)

	const belt = Instance.new("Part")
	belt.Name = "RoadBelt"
	belt.Anchored = true
	belt.Transparency = 1
	belt.CanQuery = false
	belt.Size = Vector3.new(beam.Width0, BELT_THICKNESS, (flatFinish - flatStart).Magnitude)
	belt.CFrame = CFrame.lookAt(center, center + direction)
	belt.AssemblyLinearVelocity = direction * BELT_SPEED
	belt.Parent = folder
end

function Module:Start()
	if not RunService:IsRunning() then
		return
	end
	const map = workspace:FindFirstChild("Map")
	const road = map and map:FindFirstChild("Road")
	if not road then
		return
	end
	const folder = Instance.new("Folder")
	folder.Name = "RoadBelts"
	folder.Parent = workspace
	for _, descendant in road:GetDescendants() do
		if descendant:IsA("Beam") and descendant.Name == LANE_BEAM_NAME then
			buildBelt(descendant, folder)
		end
	end
end

return Module
