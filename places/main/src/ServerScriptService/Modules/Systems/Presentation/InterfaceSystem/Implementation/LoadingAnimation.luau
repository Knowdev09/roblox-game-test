--!strict

--[[
	Where the loading screen's penguin is at a moment in time. It hops along
	the three ice floes while the game loads, from the left one to the right one
	and back, and ends on the middle one with a dab. Positions are in the Loading design's Stage, and everything
	is worked out from the time alone, so a slow frame never breaks a jump.
]]

export type Look = "Stand" | "Jump" | "Dab"

export type Pose = {
	Look: Look,
	-- Where the feet are.
	X: number,
	Y: number,
	-- Where the shadow lies, on the ice or between two floes.
	GroundY: number,
	-- 0 on the ice, 1 at the top of a jump.
	Height: number,
	-- Above 1 stretches the penguin taller and thinner, below 1 squashes it.
	Stretch: number,
	Rotation: number,
	-- How far each floe has sunk from its place in the design.
	Dips: { number },
	-- Seconds since the last landing, and where it was.
	SinceLanding: number,
	LandedX: number,
	LandedY: number,
}

const REST_SECONDS = 0.24
const JUMP_SECONDS = 0.44
const HOP_SECONDS = REST_SECONDS + JUMP_SECONDS
const JUMP_HEIGHT = 170
const JUMP_TILT = 9
-- The crouch before a jump.
const CROUCH_SECONDS = 0.12
const CROUCH = 0.14
const LANDING_SQUASH = 0.2
const AIR_STRETCH = 0.14
-- How far a floe sinks when the penguin lands on it.
const DIP = 16
const BOB = 4
const DAB_SQUASH = 0.26
-- Where the feet stand on each floe.
const STOPS = { Vector2.new(180, 460), Vector2.new(560, 490), Vector2.new(940, 460) }
const ROUTE = { 1, 2, 3, 2 }
const MIDDLE = 2
-- Left to middle, middle to right, right to middle.
const FIRST_PASS_HOPS = 3

local Module = {}

-- From the last landing until the dab has settled.
Module.DabSeconds = 0.9

-- A squash that springs back to 0, starting at 1.
local function settle(seconds: number, frequency: number): number
	return math.exp(-7 * seconds) * math.cos(frequency * seconds)
end

-- A push that swings out from 0 and back.
local function swing(seconds: number): number
	return 2 * math.exp(-7 * seconds) * math.sin(12 * seconds)
end

local function dipsAt(seconds: number, landedOn: number, sinceLanding: number): { number }
	const dips = {}
	for index in STOPS do
		dips[index] = BOB * math.sin(1.7 * seconds + index * 2)
	end
	dips[landedOn] += DIP * swing(sinceLanding)
	return dips
end

local function inAir(share: number, from: Vector2, to: Vector2): (Vector2, number, number)
	const height = 4 * share * (1 - share)
	const ground = from:Lerp(to, share)
	const tilt = if to.X == from.X then 0 else math.sign(to.X - from.X) * JUMP_TILT
	return ground, height, tilt * math.sin(2 * math.pi * share)
end

local function hopping(seconds: number): Pose
	const hop = seconds // HOP_SECONDS
	const sinceLanding = seconds % HOP_SECONDS
	const from = ROUTE[hop % #ROUTE + 1]
	const to = ROUTE[(hop + 1) % #ROUTE + 1]
	const dips = dipsAt(seconds, from, sinceLanding)
	const fromStop = STOPS[from] + Vector2.new(0, dips[from])
	const pose: Pose = {
		Look = "Stand",
		X = fromStop.X,
		Y = fromStop.Y,
		GroundY = fromStop.Y,
		Height = 0,
		Stretch = 1,
		Rotation = 0,
		Dips = dips,
		SinceLanding = sinceLanding,
		LandedX = STOPS[from].X,
		LandedY = STOPS[from].Y,
	}
	if sinceLanding < REST_SECONDS then
		const crouch = math.clamp(1 - (REST_SECONDS - sinceLanding) / CROUCH_SECONDS, 0, 1)
		-- The game opens on a resting penguin, not on a landing.
		const squash = if hop == 0 then 0 else LANDING_SQUASH * settle(sinceLanding, 16)
		pose.Stretch = 1 - squash - CROUCH * crouch
		return pose
	end

	const share = (sinceLanding - REST_SECONDS) / JUMP_SECONDS
	const toStop = STOPS[to] + Vector2.new(0, dips[to])
	const ground, height, tilt = inAir(share, fromStop, toStop)
	pose.Look = "Jump"
	pose.X = ground.X
	pose.Y = ground.Y - JUMP_HEIGHT * height
	pose.GroundY = ground.Y
	pose.Height = height
	pose.Stretch = 1 + AIR_STRETCH * (1 - height)
	pose.Rotation = tilt
	return pose
end

--[[
	When the penguin lands on the middle floe to dab. It always crosses from
	the left floe to the right one first, however soon the game is ready; a
	game that takes longer ends on the next landing in the middle.
]]
function Module.dabAt(readyAt: number): number
	const hops = math.max(math.ceil(readyAt / HOP_SECONDS), FIRST_PASS_HOPS)
	-- Every odd landing is on the middle floe.
	return (if hops % 2 == 1 then hops else hops + 1) * HOP_SECONDS
end

--[[
	The penguin's pose, seconds after the screen showed. readyAt is when the
	game finished loading, on the same clock, or nil while it loads.
]]
function Module.pose(seconds: number, readyAt: number?): Pose
	const dabAt = if readyAt then Module.dabAt(readyAt) else math.huge
	if seconds < dabAt then
		return hopping(seconds)
	end

	const sinceLanding = seconds - dabAt
	const dips = dipsAt(seconds, MIDDLE, sinceLanding)
	const middle = STOPS[MIDDLE] + Vector2.new(0, dips[MIDDLE])
	return {
		Look = "Dab",
		X = middle.X,
		Y = middle.Y,
		GroundY = middle.Y,
		Height = 0,
		Stretch = 1 - DAB_SQUASH * settle(sinceLanding, 13),
		Rotation = 0,
		Dips = dips,
		SinceLanding = sinceLanding,
		LandedX = STOPS[MIDDLE].X,
		LandedY = STOPS[MIDDLE].Y,
	}
end

--[[
	The pose for players who turned motion down: still on the middle floe,
	dabbing once the game is ready.
]]
function Module.stillPose(isReady: boolean): Pose
	const middle = STOPS[MIDDLE]
	return {
		Look = if isReady then "Dab" else "Stand",
		X = middle.X,
		Y = middle.Y,
		GroundY = middle.Y,
		Height = 0,
		Stretch = 1,
		Rotation = 0,
		Dips = { 0, 0, 0 },
		SinceLanding = math.huge,
		LandedX = middle.X,
		LandedY = middle.Y,
	}
end

return Module
