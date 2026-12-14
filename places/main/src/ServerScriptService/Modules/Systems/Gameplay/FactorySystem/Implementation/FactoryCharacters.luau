--!strict

--[[
	The people of a factory: workers, carriers and customers. They only exist on
	the client, which moves them by itself from the factory's times.

	PLACEHOLDER looks: plain colored characters, until the game has its own.
]]

const Players = game:GetService("Players")

-- Roblox's default R15 animations.
const IDLE_ANIMATION = "rbxassetid://507766388"
const WALK_ANIMATION = "rbxassetid://507777826"
const WORK_ANIMATION = "rbxassetid://522635514"
const SKIN_COLORS = {
	Color3.fromRGB(255, 204, 153),
	Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(124, 92, 70),
	Color3.fromRGB(234, 184, 146),
}
const SHIRT_COLORS = {
	Color3.fromRGB(13, 105, 172),
	Color3.fromRGB(196, 40, 28),
	Color3.fromRGB(75, 151, 75),
	Color3.fromRGB(245, 205, 48),
	Color3.fromRGB(107, 50, 124),
	Color3.fromRGB(226, 155, 64),
}
const PANTS_COLOR = Color3.fromRGB(50, 60, 80)
const WORKER_COLOR = Color3.fromRGB(255, 140, 0)
const CARRIER_COLOR = Color3.fromRGB(0, 120, 255)
const HAT_COLOR = Color3.fromRGB(255, 205, 40)
-- Turning faster than this looks like a snap.
const TURN_SPEED = 10

export type Look = "Worker" | "Carrier" | "Customer"
export type Motion = "Idle" | "Walk" | "Work"
export type Character = {
	Model: Model,
	Root: BasePart,
	-- From the ground to the middle of the root part.
	Height: number,
	Tracks: { [Motion]: AnimationTrack },
	Motion: Motion?,
	Facing: Vector3,
}

local Module = {}

local template: Model? = nil

--[[
	Makes the model every character is copied from. Yields. Characters can't be
	made before it returns.
]]
function Module.prepareAsync()
	const model = Players:CreateHumanoidModelFromDescriptionAsync(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") or descendant:IsA("Sound") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	const humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	template = model
end

function Module.isReady(): boolean
	return template ~= nil
end

local function addHat(model: Model, color: Color3)
	const head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	for _, size in { Vector3.new(0.35, 1.45, 1.45), Vector3.new(0.12, 1.9, 1.9) } do
		const hat = Instance.new("Part")
		hat.CanCollide = false
		hat.CanQuery = false
		hat.CanTouch = false
		hat.Color = color
		hat.Massless = true
		hat.Material = Enum.Material.SmoothPlastic
		hat.Shape = Enum.PartType.Cylinder
		hat.Size = size
		const weld = Instance.new("Weld")
		weld.Part0 = head
		weld.Part1 = hat
		-- A cylinder lies along X, so it is turned to point up.
		weld.C0 = CFrame.new(0, head.Size.Y / 2 + size.X / 2 - 0.1, 0)
			* CFrame.Angles(0, 0, math.pi / 2)
		weld.Parent = hat
		hat.Parent = model
	end
end

--[[
	A new character in the parent. The same seed gives the same colors.
]]
function Module.create(look: Look, seed: number, parent: Instance): Character
	assert(template, "prepareAsync must finish before create")
	const model = template:Clone()
	model.Name = look
	const random = Random.new(seed)
	const skin = SKIN_COLORS[random:NextInteger(1, #SKIN_COLORS)]
	const shirt = if look == "Worker"
		then WORKER_COLOR
		elseif look == "Carrier" then CARRIER_COLOR
		else SHIRT_COLORS[random:NextInteger(1, #SHIRT_COLORS)]
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			const name = part.Name
			if string.find(name, "Torso") or string.find(name, "UpperArm") then
				part.Color = shirt
			elseif string.find(name, "Leg") or string.find(name, "Foot") then
				part.Color = PANTS_COLOR
			else
				part.Color = skin
			end
		end
	end
	-- Body colors would paint over them.
	const bodyColors = model:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors:Destroy()
	end
	if look ~= "Customer" then
		addHat(model, if look == "Carrier" then CARRIER_COLOR else HAT_COLOR)
	end

	const root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	const humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	root.Anchored = true
	model.Parent = parent

	const animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	const tracks: { [Motion]: AnimationTrack } = {}
	for motion: any, id in
		{ Idle = IDLE_ANIMATION, Walk = WALK_ANIMATION, Work = WORK_ANIMATION } :: { [string]: string }
	do
		const animation = Instance.new("Animation")
		animation.AnimationId = id
		const track = (animator :: Animator):LoadAnimation(animation)
		track.Looped = true
		tracks[motion] = track
	end
	return {
		Model = model,
		Root = root,
		Height = humanoid.HipHeight + root.Size.Y / 2,
		Tracks = tracks,
		Motion = nil,
		Facing = -Vector3.zAxis,
	}
end

--[[
	Puts the character on the ground at a point, turning toward a direction.
]]
function Module.move(
	character: Character,
	point: Vector3,
	direction: Vector3,
	motion: Motion,
	deltaTime: number
)
	const flat = direction * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.01 then
		const turned = character.Facing:Lerp(flat.Unit, math.min(deltaTime * TURN_SPEED, 1))
		-- Halfway through a full turn the two cancel out.
		character.Facing = if turned.Magnitude > 0.1 then turned.Unit else flat.Unit
	end
	character.Root.CFrame =
		CFrame.lookAlong(point + Vector3.yAxis * character.Height, character.Facing)
	if character.Motion ~= motion then
		if character.Motion then
			character.Tracks[character.Motion]:Stop()
		end
		character.Motion = motion
		character.Tracks[motion]:Play()
	end
end

return Module
