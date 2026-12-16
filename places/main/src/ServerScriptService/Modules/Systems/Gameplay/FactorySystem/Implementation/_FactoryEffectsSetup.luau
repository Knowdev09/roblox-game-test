--!strict

--[[
	Plays the factory's particle effects: the moments the scene draws, and a
	burst at the player when they buy something.
]]

const Players = game:GetService("Players")

const FactoryClientService = require("../SystemPackage/FactoryClientService")
const FactoryEffects = require("./FactoryEffects")

const CUE_BURSTS: { [string]: FactoryEffects.Burst } = {
	PartDone = "Land",
	Combine = "Poof",
	Land = "Land",
	Sale = "Cash",
}
-- Reveal cues are named Reveal/<rarity>.
const REVEAL_COLORS: { [string]: ColorSequence } = {
	Rare = ColorSequence.new(Color3.fromRGB(59, 164, 255)),
	Epic = ColorSequence.new(Color3.fromRGB(215, 63, 226)),
	Legendary = ColorSequence.new(Color3.fromRGB(243, 239, 16)),
	Mythic = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 230, 90)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(124, 211, 255)),
	}),
}
const PROGRESS_BURSTS: { [string]: FactoryEffects.Burst } = {
	Upgrade = "Confetti",
	Staff = "Confetti",
	Slots = "Confetti",
	BuyFloor = "Confetti",
	Built = "Confetti",
}

local Module = {}

function Module:Start()
	FactoryClientService.Cued:Connect(function(name: string, position: Vector3)
		const burst = CUE_BURSTS[name]
		const revealColor = REVEAL_COLORS[string.match(name, "^Reveal/(%a+)$") or ""]
		if burst then
			FactoryEffects.burst(burst :: FactoryEffects.Burst, position)
		elseif revealColor then
			FactoryEffects.burst("Reveal", position, revealColor)
		end
	end)
	FactoryClientService.Progressed:Connect(function(action: string)
		const burst = PROGRESS_BURSTS[action]
		const character = Players.LocalPlayer.Character
		const root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if burst and root and root:IsA("BasePart") then
			FactoryEffects.burst(burst :: FactoryEffects.Burst, root.Position)
		end
	end)
end

return Module
