--!strict

--[[
	Particle effects for the factory's moments: one-shot bursts at a point,
	the dust while a part is crafted, and the glow around mutated brainrots.
]]

const Debris = game:GetService("Debris")

const SMOKE = "rbxasset://textures/particles/smoke_main.dds"
const SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

export type Burst = "Poof" | "Land" | "Cash" | "Confetti" | "Reveal"

type Style = {
	Texture: string,
	Color: ColorSequence,
	Count: number,
	Size: NumberSequence,
	Speed: NumberRange,
	Lifetime: NumberRange,
	Spread: number,
	-- Studs a second squared, up is positive.
	Gravity: number,
	LightEmission: number,
}

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(1, to),
	})
end

const STYLES: { [string]: Style } = {
	-- The parts combining into a brainrot.
	Poof = {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Count = 18,
		Size = fade(1.6, 3.4),
		Speed = NumberRange.new(6, 10),
		Lifetime = NumberRange.new(0.5, 0.8),
		Spread = 180,
		Gravity = 2,
		LightEmission = 0.2,
	},
	-- A brainrot landing on its display slot.
	Land = {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(235, 225, 210)),
		Count = 10,
		Size = fade(0.8, 2),
		Speed = NumberRange.new(4, 7),
		Lifetime = NumberRange.new(0.35, 0.55),
		Spread = 90,
		Gravity = -4,
		LightEmission = 0,
	},
	-- A customer paying at the counter.
	Cash = {
		Texture = SPARKLE,
		Color = ColorSequence.new(Color3.fromRGB(91, 230, 91), Color3.fromRGB(255, 230, 90)),
		Count = 14,
		Size = fade(1.4, 0.3),
		Speed = NumberRange.new(8, 13),
		Lifetime = NumberRange.new(0.5, 0.9),
		Spread = 40,
		Gravity = -25,
		LightEmission = 0,
	},
	-- A rare brainrot coming out of its parts; colored by rarity.
	Reveal = {
		Texture = SPARKLE,
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
		Count = 40,
		Size = fade(2.2, 0.4),
		Speed = NumberRange.new(10, 18),
		Lifetime = NumberRange.new(0.7, 1.2),
		Spread = 180,
		Gravity = -6,
		LightEmission = 0.5,
	},
	-- Buying a button, a floor or building the factory.
	Confetti = {
		Texture = SPARKLE,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 110)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 230, 90)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(124, 211, 255)),
		}),
		Count = 30,
		Size = fade(1.2, 0.3),
		Speed = NumberRange.new(12, 20),
		Lifetime = NumberRange.new(0.7, 1.2),
		Spread = 35,
		Gravity = -30,
		LightEmission = 0,
	},
}

const AURA_COLORS: { [string]: Color3 } = {
	Gold = Color3.fromRGB(255, 210, 78),
	Diamond = Color3.fromRGB(124, 230, 255),
}

local Module = {}

local folder: Folder? = nil

local function getFolder(): Folder
	if not folder or not folder.Parent then
		const created = Instance.new("Folder")
		created.Name = "FactoryEffects"
		created.Parent = workspace
		folder = created
	end
	return folder :: Folder
end

local function emitter(style: Style): ParticleEmitter
	const created = Instance.new("ParticleEmitter")
	created.Texture = style.Texture
	created.Color = style.Color
	created.Size = style.Size
	created.Transparency = fade(0, 1)
	created.Speed = style.Speed
	created.Lifetime = style.Lifetime
	created.SpreadAngle = Vector2.new(style.Spread, style.Spread)
	created.Acceleration = Vector3.yAxis * style.Gravity
	created.LightEmission = style.LightEmission
	created.Rotation = NumberRange.new(0, 360)
	created.RotSpeed = NumberRange.new(-90, 90)
	created.EmissionDirection = Enum.NormalId.Top
	created.Enabled = false
	return created
end

--[[
	Plays a burst at a point in the world, in its own colors or the ones
	given. It cleans itself up.
]]
function Module.burst(kind: Burst, position: Vector3, color: ColorSequence?)
	const style = STYLES[kind]
	const anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(position)
	const particles = emitter(style)
	if color then
		particles.Color = color
	end
	particles.Parent = anchor
	anchor.Parent = getFolder()
	particles:Emit(style.Count)
	Debris:AddItem(anchor, style.Lifetime.Max + 0.5)
end

--[[
	Dust rising from a part while it is crafted. Turn it on and off with
	Enabled.
]]
function Module.attachDust(part: BasePart): ParticleEmitter
	const dust = emitter(STYLES.Land)
	dust.Rate = 14
	dust.Size = fade(0.5, 1.4)
	dust.Speed = NumberRange.new(2, 4)
	dust.Parent = part
	return dust
end

--[[
	A slow sparkle around a mutated brainrot, from the middle of its height.
	Normal ones get none.
]]
function Module.attachAura(base: BasePart, height: number, mutation: string)
	const color = AURA_COLORS[mutation]
	if not color then
		return
	end
	const middle = Instance.new("Attachment")
	middle.Position = Vector3.yAxis * height / 2
	middle.Parent = base
	const aura = emitter(STYLES.Cash)
	aura.Color = ColorSequence.new(color)
	aura.Rate = 6
	aura.Speed = NumberRange.new(1.5, 2.5)
	aura.Lifetime = NumberRange.new(0.8, 1.2)
	aura.SpreadAngle = Vector2.new(180, 180)
	aura.Acceleration = Vector3.yAxis * 1.5
	aura.Enabled = true
	aura.Parent = middle
end

return Module
