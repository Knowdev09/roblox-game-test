--!strict

--[[
	The people of a factory: workers, carriers and customers. They only exist on
	the client, which moves them by itself from the factory's times.

	Customers wear the avatars of the viewer's friends. Workers and carriers wear
	a uniform of free Roblox catalog items, and customers past the friends wear
	free hair and pants. When the catalog can't load, everyone is a plain colored
	character instead.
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
-- Free catalog items made by Roblox, by asset id.
const HAIRS = { 63690008, 376524487, 451220849, 1772336109 }
const UNIFORMS = {
	Worker = { Shirt = 382538059, Pants = 382537569, Hat = 48474313, Hairs = HAIRS },
	-- The carrier's box hat covers the whole head, so hair would poke through.
	Carrier = { Shirt = 398633584, Pants = 398633812, Hat = 4819740796, Hairs = { 0 } },
}
const CUSTOMER_PANTS = { 382537569, 398633812, 398635338 }
const MAX_FRIEND_LOOKS = 12
-- With fewer friends than this, dressed characters make up the rest, so the
-- same few faces don't keep coming back.
const MIN_CUSTOMER_LOOKS = 5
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
const friendTemplates: { Model } = {}
const dressedTemplates: { [Look]: { Model } } = { Worker = {}, Carrier = {}, Customer = {} }
const lookRandom = Random.new()
local lastCustomerLook = 0

local function prepareModel(model: Model)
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
end

local function friendIdsAsync(): { number }
	const ids = {}
	-- Fails when the friends service is down: customers stay colored then.
	const ok, pages = pcall(function()
		return Players:GetFriendsAsync(Players.LocalPlayer.UserId)
	end)
	if not ok then
		return ids
	end
	while #ids < MAX_FRIEND_LOOKS do
		for _, friend in pages:GetCurrentPage() do
			if #ids < MAX_FRIEND_LOOKS then
				table.insert(ids, friend.Id)
			end
		end
		if pages.IsFinished or not pcall(function()
			pages:AdvanceToNextPageAsync()
		end) then
			break
		end
	end
	return ids
end

local function loadFriendLooksAsync()
	for _, userId in friendIdsAsync() do
		-- Fails for a friend whose avatar can't load: they are skipped.
		const ok, model = pcall(function()
			const description = Players:GetHumanoidDescriptionFromUserIdAsync(userId)
			return Players:CreateHumanoidModelFromDescriptionAsync(
				description,
				Enum.HumanoidRigType.R15
			)
		end)
		if ok then
			prepareModel(model)
			table.insert(friendTemplates, model)
		end
	end
end

-- Hair 0 means none.
type Outfit = { Shirt: number?, Pants: number, Hat: number?, Hair: number }

-- Nil when an item fails to load: that look is left out.
local function dressAsync(outfit: Outfit): Model?
	const description = Instance.new("HumanoidDescription")
	description.Shirt = outfit.Shirt or 0
	description.Pants = outfit.Pants
	description.HairAccessory = if outfit.Hair == 0 then "" else tostring(outfit.Hair)
	description.HatAccessory = if outfit.Hat then tostring(outfit.Hat) else ""
	const ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(
			description,
			Enum.HumanoidRigType.R15
		)
	end)
	if not ok then
		return nil
	end
	prepareModel(model)
	return model
end

-- Dresses every look at once, so loading takes as long as the slowest one.
local function loadOutfitsAsync()
	const outfits: { { Look: Look, Outfit: Outfit } } = {}
	for look: any, uniform: typeof(UNIFORMS.Worker) in UNIFORMS :: any do
		for _, hair in uniform.Hairs do
			table.insert(outfits, {
				Look = look,
				Outfit = {
					Shirt = uniform.Shirt,
					Pants = uniform.Pants,
					Hat = uniform.Hat,
					Hair = hair,
				},
			})
		end
	end
	for _, hair in HAIRS do
		for _, pants in CUSTOMER_PANTS do
			table.insert(outfits, { Look = "Customer", Outfit = { Pants = pants, Hair = hair } })
		end
	end
	const thread = coroutine.running()
	local remaining = #outfits
	for _, entry in outfits do
		task.spawn(function()
			const model = dressAsync(entry.Outfit)
			if model then
				table.insert(dressedTemplates[entry.Look], model)
			end
			remaining -= 1
			if remaining == 0 then
				task.spawn(thread)
			end
		end)
	end
	if remaining > 0 then
		coroutine.yield()
	end
end

--[[
	Makes the models every character is copied from. Yields. Characters can't be
	made before it returns. Friends' looks keep loading after it.
]]
function Module.prepareAsync()
	const model = Players:CreateHumanoidModelFromDescriptionAsync(
		Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15
	)
	prepareModel(model)
	loadOutfitsAsync()
	template = model
	task.spawn(loadFriendLooksAsync)
end

-- A friend's look for the next customer, or nil for a colored one. Never the
-- same look twice in a row.
local function nextFriendLook(): Model?
	const count = math.max(#friendTemplates, MIN_CUSTOMER_LOOKS)
	local look = lookRandom:NextInteger(1, count)
	if look == lastCustomerLook then
		look = look % count + 1
	end
	lastCustomerLook = look
	return friendTemplates[look]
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

-- Skin color on a dressed character; a customer without a shirt also gets a
-- colored torso.
local function setSkin(model: Model, look: Look, random: Random)
	const bodyColors = model:FindFirstChildOfClass("BodyColors")
	if not bodyColors then
		return
	end
	const skin = SKIN_COLORS[random:NextInteger(1, #SKIN_COLORS)]
	bodyColors.HeadColor3 = skin
	bodyColors.LeftArmColor3 = skin
	bodyColors.RightArmColor3 = skin
	bodyColors.LeftLegColor3 = skin
	bodyColors.RightLegColor3 = skin
	bodyColors.TorsoColor3 = if look == "Customer"
		then SHIRT_COLORS[random:NextInteger(1, #SHIRT_COLORS)]
		else skin
	if look == "Customer" then
		bodyColors.LeftArmColor3 = bodyColors.TorsoColor3
		bodyColors.RightArmColor3 = bodyColors.TorsoColor3
	end
end

-- Plain colors: skin, a shirt by role, and pants.
local function paint(model: Model, look: Look, random: Random)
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
end

--[[
	A new character in the parent. The same seed gives the same colors.
]]
function Module.create(look: Look, seed: number, parent: Instance): Character
	assert(template, "prepareAsync must finish before create")
	const friendLook = if look == "Customer" then nextFriendLook() else nil
	const random = Random.new(seed)
	const dressed = dressedTemplates[look]
	const dressedLook = if friendLook or #dressed == 0
		then nil
		else dressed[random:NextInteger(1, #dressed)]
	const model = (friendLook or dressedLook or template):Clone()
	model.Name = look
	if dressedLook then
		setSkin(model, look, random)
	elseif not friendLook then
		paint(model, look, random)
		if look ~= "Customer" then
			addHat(model, if look == "Carrier" then CARRIER_COLOR else HAT_COLOR)
		end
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
