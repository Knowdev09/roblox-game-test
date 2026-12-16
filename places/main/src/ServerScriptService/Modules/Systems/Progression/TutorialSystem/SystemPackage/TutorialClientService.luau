--!strict

--[[
	What the tutorial tells the player right now.
]]

const Signal = require("@game/ReplicatedStorage/Packages/Signal")

export type Guide = {
	Step: number,
	StepCount: number,
	Text: string,
	-- 0 to 1, how far along this step is.
	Progress: number,
	-- Nothing to walk to: the player waits, for cash to come in.
	IsWaiting: boolean,
}

local Module = {}

-- Fires with the guide when it changes, or nil once there is nothing to show.
Module.GuideChanged = Signal.new()
-- Fires when the player finishes the last step.
Module.Completed = Signal.new()

local guide: Guide? = nil

function Module:GetGuide(): Guide?
	return guide
end

function Module:SetGuide(newGuide: Guide?)
	const old = guide
	if
		old == newGuide
		or (
			old
			and newGuide
			and old.Step == newGuide.Step
			and old.Text == newGuide.Text
			and old.Progress == newGuide.Progress
			and old.IsWaiting == newGuide.IsWaiting
		)
	then
		return
	end
	guide = newGuide
	Module.GuideChanged:Fire(newGuide)
end

return Module
