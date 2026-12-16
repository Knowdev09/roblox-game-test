--!strict

--[[
	Copies of the brainrot models in ReplicatedStorage.Brainrots, sized and set
	up to be moved around by code.
]]

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const BASE_SIZE = Vector3.one * 0.2
const SILHOUETTE_COLOR = Color3.fromRGB(20, 20, 26)
const TOKEN_COLOR = Color3.fromRGB(255, 196, 46)

export type Built = {
	Model: Model,
	-- An unrotated, invisible part at the brainrot's feet. Everything is
	-- joined to it, and the brainrot faces its front.
	Base: BasePart,
	-- Studs from its feet to its top.
	Height: number,
}

local Module = {}

-- What the factory makes instead of a brainrot: a roll token, drawn as a coin.
Module.TokenKey = "Token"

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

-- shortcut: a plain gold coin stands in for the token model on the Build List.
local function buildToken(): Model
	const model = Instance.new("Model")
	model.Name = Module.TokenKey
	const coin = Instance.new("Part")
	coin.Name = "Coin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.4, 2, 2)
	-- A cylinder's flat faces point along X; turn them to face the front.
	coin.CFrame = CFrame.Angles(0, math.pi / 2, 0)
	coin.Color = TOKEN_COLOR
	coin.Material = Enum.Material.Foil
	coin.Parent = model
	return model
end

--[[
	A copy of an entry's model whose longest side is size studs, or nil when it
	has no model. The copy has no parent, collides with nothing and is not
	anchored: anchor or weld its Base.
]]
function Module.build(key: string, size: number): Built?
	if key == Module.TokenKey then
		return Module.fromTemplate(buildToken(), size)
	end
	const entry = BrainrotCatalog.getEntry(key)
	const brainrots = ReplicatedStorage:FindFirstChild("Brainrots") :: any
	const template = if entry and brainrots
		then brainrots.Models[entry.Mutation]:FindFirstChild(entry.Name)
		else nil
	return if template then Module.fromTemplate(template, size) else nil
end

--[[
	A copy of any model, sized and set up the way build does it.
]]
function Module.fromTemplate(template: Instance, size: number): Built
	const model = template:Clone() :: Model
	local low, high = worldBounds(model)
	const extents = high - low
	model:ScaleTo(model:GetScale() * size / math.max(extents.X, extents.Y, extents.Z))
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
	const weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	-- The only part of nearly every model; the others are jointed to it.
	weld.Part1 = model:FindFirstChildWhichIsA("BasePart", true) :: BasePart
	weld.Parent = base
	return { Model = model, Base = base :: BasePart, Height = high.Y - low.Y }
end

--[[
	A plain black copy of a floor brainrot's model, for a part still being
	made: the real look appears once the parts combine.
]]
function Module.silhouette(name: string, size: number): Built?
	const built = Module.build(BrainrotCatalog.entryKey("Normal", name), size)
	if not built then
		return nil
	end
	for _, descendant in built.Model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Color = SILHOUETTE_COLOR
			descendant.Material = Enum.Material.SmoothPlastic
			descendant.Reflectance = 0
			if descendant:IsA("MeshPart") then
				descendant.TextureID = ""
			end
		elseif
			descendant:IsA("SurfaceAppearance")
			or descendant:IsA("Decal")
			or descendant:IsA("Texture")
		then
			descendant:Destroy()
		end
	end
	return built
end

--[[
	Loops the entry's idle animation. Its model must be in the world already.
]]
function Module.playIdle(container: Instance, key: string)
	const entry = BrainrotCatalog.getEntry(key)
	const brainrots = ReplicatedStorage:FindFirstChild("Brainrots") :: any
	const animator = container:FindFirstChildWhichIsA("Animator", true)
	const idle = if entry and brainrots then brainrots.Idles:FindFirstChild(entry.Name) else nil
	if animator and idle then
		const track = animator:LoadAnimation(idle)
		track.Looped = true
		track:Play()
	end
end

return Module
