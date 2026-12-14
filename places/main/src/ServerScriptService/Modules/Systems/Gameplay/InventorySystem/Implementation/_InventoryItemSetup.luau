--!strict

--[[
	Makes the inventory's items brainrots: an item's key is the brainrot's
	entry key, and its tool carries the brainrot above the player's head, with
	both hands up to it.
]]

const CollectionService = game:GetService("CollectionService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const InventoryServerService = require("../SystemPackage/InventoryServerService")
const HeldBrainrot = require("./HeldBrainrot")

-- The longest side of a held brainrot, in studs. Larger ones push the label up
-- under the cash plate at the default zoom.
const HELD_SIZE = 4
-- Between the top of the head and the brainrot's feet.
const HEAD_GAP = 0.3
-- From the middle of the head to each hand, sideways.
const HAND_SPREAD = 0.9
const BASE_SIZE = Vector3.one * 0.2

local Module = {}

-- The box around a model, with its sides along the world's axes. The models'
-- pivots point every way, so a pivot's own box says nothing about their feet.
local function worldBounds(model: Model): (Vector3, Vector3)
	local low = Vector3.one * math.huge
	local high = -low
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			const half = part.Size / 2
			const right = part.CFrame.RightVector:Abs() * half.X
			const up = part.CFrame.UpVector:Abs() * half.Y
			const back = part.CFrame.LookVector:Abs() * half.Z
			const reach = right + up + back
			low = low:Min(part.Position - reach)
			high = high:Max(part.Position + reach)
		end
	end
	return low, high
end

local function reachFor(
	side: "Left" | "Right",
	character: Model,
	humanoid: Humanoid,
	target: Attachment
): IKControl?
	const upperArm = character:FindFirstChild(side .. "UpperArm")
	const hand = character:FindFirstChild(side .. "Hand")
	if not upperArm or not hand then
		return nil
	end
	const control = Instance.new("IKControl")
	control.Name = `Hold{side}`
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = upperArm
	control.EndEffector = hand
	control.Target = target
	control.Parent = humanoid
	return control
end

local function playIdle(tool: Tool, name: string)
	const animator = tool:FindFirstChildWhichIsA("Animator", true)
	const idle = ReplicatedStorage.Brainrots.Idles:FindFirstChild(name)
	if animator and idle then
		const track = animator:LoadAnimation(idle)
		track.Looped = true
		track:Play()
	end
end

local function buildTool(key: string, character: Model): (Tool?, number)
	const entry = BrainrotCatalog.getEntry(key)
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	const root = character:FindFirstChild("HumanoidRootPart")
	const head = character:FindFirstChild("Head")
	if
		not entry
		or not humanoid
		or not root
		or not root:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
	then
		return nil, 0
	end
	const brainrots = ReplicatedStorage:WaitForChild("Brainrots")
	const template = brainrots.Models[entry.Mutation]:FindFirstChild(entry.Name)
	if not template then
		return nil, 0
	end

	const model = template:Clone()
	local low, high = worldBounds(model)
	const size = high - low
	model:ScaleTo(model:GetScale() * HELD_SIZE / math.max(size.X, size.Y, size.Z))
	low, high = worldBounds(model)

	-- Every stored model faces -Z, the way a character does, so an unrotated
	-- part at its feet carries it facing forward.
	const base = Instance.new("Part")
	base.Name = "Base"
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Massless = true
	base.Size = BASE_SIZE
	base.Transparency = 1
	base.CFrame = CFrame.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	const modelWeld = Instance.new("WeldConstraint")
	modelWeld.Part0 = base
	-- The only part of nearly every model; the others are jointed to it.
	modelWeld.Part1 = model:FindFirstChildWhichIsA("BasePart", true)
	modelWeld.Parent = base

	const headCenter = root.CFrame:PointToObjectSpace(head.Position).Y
	const feet = head.Size.Y / 2 + HEAD_GAP
	const carry = Instance.new("Weld")
	carry.Name = "Carry"
	carry.Part0 = root
	carry.Part1 = base
	carry.C0 = CFrame.new(0, headCenter + feet, 0)
	carry.Parent = base

	const tool = Instance.new("Tool")
	tool.Name = entry.Name
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	-- Without a Handle, the default animations don't stretch the right arm out.
	tool.RequiresHandle = false
	base.Parent = tool
	model.Parent = tool

	for side: "Left" | "Right", direction in { Left = -1, Right = 1 } :: { [any]: number } do
		const grip = Instance.new("Attachment")
		grip.Name = side .. "Grip"
		grip.Position = Vector3.new(direction * HAND_SPREAD, 0, 0)
		grip.Parent = base
		const control = reachFor(side, character, humanoid, grip)
		if control then
			tool.Destroying:Once(function()
				control:Destroy()
			end)
		end
	end

	const top = feet + high.Y - low.Y
	base:SetAttribute(HeldBrainrot.KeyAttribute, key)
	base:SetAttribute(HeldBrainrot.HeightAttribute, high.Y - low.Y)
	CollectionService:AddTag(base, HeldBrainrot.Tag)

	-- An animation only loads once its animator is in the world.
	tool.AncestryChanged:Once(function()
		if tool:IsDescendantOf(workspace) then
			playIdle(tool, entry.Name)
		end
	end)
	return tool, top
end

function Module:Init()
	InventoryServerService:SetItemCheck(BrainrotCatalog.hasEntry)
	InventoryServerService:SetToolBuilder(buildTool)
end

return Module
