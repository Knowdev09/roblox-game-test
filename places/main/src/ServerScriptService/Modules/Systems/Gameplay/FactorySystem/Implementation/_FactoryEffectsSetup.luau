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
		if burst then
			FactoryEffects.burst(burst :: FactoryEffects.Burst, position)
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
