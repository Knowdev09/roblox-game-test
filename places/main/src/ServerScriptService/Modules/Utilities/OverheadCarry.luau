--!strict

--[[
	Builds a tool that carries something above a character's head, with both
	hands up to it.
]]

const CollectionService = game:GetService("CollectionService")

const BrainrotModels = require("./BrainrotModels")
const HeldBrainrot = require("./HeldBrainrot")

-- The longest side of a carried brainrot, in studs. Larger ones push its label
-- up under the cash plate at the default zoom.
const BRAINROT_SIZE = 4
-- Between the top of the head and the feet of what is carried.
const HEAD_GAP = 0.3
-- From the middle of the head to each hand, sideways.
const HAND_SPREAD = 0.9

local Module = {}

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

--[[
	A tool carrying the model, joined to base: the part at its feet. Put it in
	the character to show it. Returns nil for a character that can't carry, and
	how many studs the base sits above the middle of the head.
]]
function Module.build(
	character: Model,
	name: string,
	model: Instance,
	base: BasePart
): (Tool?, number)
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	const root = character:FindFirstChild("HumanoidRootPart")
	const head = character:FindFirstChild("Head")
	if
		not humanoid
		or not root
		or not root:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
	then
		return nil, 0
	end

	const headCenter = root.CFrame:PointToObjectSpace(head.Position).Y
	const feet = head.Size.Y / 2 + HEAD_GAP
	const carry = Instance.new("Weld")
	carry.Name = "Carry"
	carry.Part0 = root
	carry.Part1 = base
	carry.C0 = CFrame.new(0, headCenter + feet, 0)
	carry.Parent = base

	const tool = Instance.new("Tool")
	tool.Name = name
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

	return tool, feet
end

--[[
	A tool carrying a brainrot, with its label and idle animation. Returns nil
	for an unknown one, and how many studs it reaches above the middle of the
	head.
]]
function Module.buildBrainrot(character: Model, key: string): (Tool?, number)
	const built = BrainrotModels.build(key, BRAINROT_SIZE)
	if not built then
		return nil, 0
	end
	const tool, feet = Module.build(character, built.Model.Name, built.Model, built.Base)
	if not tool then
		return nil, 0
	end
	built.Base:SetAttribute(HeldBrainrot.KeyAttribute, key)
	built.Base:SetAttribute(HeldBrainrot.HeightAttribute, built.Height)
	CollectionService:AddTag(built.Base, HeldBrainrot.Tag)

	-- An animation only loads once its animator is in the world.
	tool.AncestryChanged:Once(function()
		if tool:IsDescendantOf(workspace) then
			BrainrotModels.playIdle(tool, key)
		end
	end)
	return tool, feet + built.Height
end

return Module
