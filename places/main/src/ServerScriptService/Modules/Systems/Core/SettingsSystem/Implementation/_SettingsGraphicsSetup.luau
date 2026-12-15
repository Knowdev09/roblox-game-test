--!strict

--[[
	Low Graphics: no shadows, particles or screen effects, for slow devices.
	Everything comes back as it was when it is turned off.
]]

const Lighting = game:GetService("Lighting")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

-- Effects that cost the most to draw and change nothing the player needs.
const EFFECT_CLASSES = {
	"ParticleEmitter",
	"Trail",
	"Smoke",
	"Fire",
	"Sparkles",
	"BloomEffect",
	"BlurEffect",
	"DepthOfFieldEffect",
	"SunRaysEffect",
}

local Module = {}

local isLow = false
-- What each effect we turned off was set to, to give it back.
const turnedOff: { [Instance]: boolean } = {}
local globalShadows = Lighting.GlobalShadows

local function isEffect(instance: Instance): boolean
	for _, className in EFFECT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function turnOff(instance: Instance)
	if not isEffect(instance) or turnedOff[instance] ~= nil then
		return
	end
	const effect = instance :: any
	turnedOff[instance] = effect.Enabled
	effect.Enabled = false
end

local function apply(isNowLow: boolean)
	if isNowLow == isLow then
		return
	end
	isLow = isNowLow
	if isLow then
		globalShadows = Lighting.GlobalShadows
		Lighting.GlobalShadows = false
		for _, root in { workspace, Lighting } do
			for _, instance in root:GetDescendants() do
				turnOff(instance)
			end
		end
	else
		Lighting.GlobalShadows = globalShadows
		for instance, wasEnabled in turnedOff do
			if instance.Parent then
				(instance :: any).Enabled = wasEnabled
			end
		end
		table.clear(turnedOff)
	end
end

function Module:Start()
	for _, root in { workspace, Lighting } do
		root.DescendantAdded:Connect(function(instance: Instance)
			if isLow then
				turnOff(instance)
			end
		end)
	end
	workspace.DescendantRemoving:Connect(function(instance: Instance)
		turnedOff[instance] = nil
	end)
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		apply(data.Settings.LowGraphics())
		data.Settings.Changed(function()
			apply(data.Settings.LowGraphics())
		end)
	end)
end

return Module
