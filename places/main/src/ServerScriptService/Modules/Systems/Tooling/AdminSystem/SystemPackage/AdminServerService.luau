--!strict

--[[
	Runs admin actions. Every request is checked here against the admin ids,
	whatever the sender's screen shows. An action is logged before it runs, and
	one that could not be logged does not run. A dangerous one first answers
	with what it will do and waits for that same admin to confirm it.
]]

const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const AdminLog = require("./AdminLog")
const AdminTypes = require("./AdminTypes")

const REQUEST_COOLDOWN = 0.25
const CONFIRM_SECONDS = 60

type Result = AdminTypes.Result

-- A checked request, ready to run.
export type Plan = {
	-- What it does and to whom, for the log and the confirmation.
	Detail: string,
	-- Whether the admin must say yes first.
	NeedsConfirm: boolean,
	-- What they must type to say yes, for the most dangerous ones.
	Phrase: string?,
	-- Does it. Returns whether it worked, and what to tell the admin.
	RunAsync: () -> (boolean, string),
}
--[[
	Checks a request's payload, which can be anything. Returns the plan, or
	nil and why not.
]]
export type Planner = (admin: Player, payload: { [any]: unknown }) -> (Plan?, string?)
-- Answers a question of the panel, such as the list of bans. Changes nothing.
export type View = (admin: Player, payload: { [any]: unknown }) -> any
type Pending = { Token: string, Name: string, Plan: Plan, ExpiresAt: number }

local Module = {}

const adminIds: { [number]: boolean } = {}
const planners: { [string]: Planner } = {}
const views: { [string]: View } = {}
const pending: { [Player]: Pending } = {}

--[[
	Makes a user an admin. An id that is not a real user's is ignored.
]]
function Module:AddAdmin(userId: unknown)
	if typeof(userId) == "number" and userId > 0 and userId % 1 == 0 then
		adminIds[userId] = true
	end
end

function Module:IsAdmin(userId: number): boolean
	return adminIds[userId] == true
end

function Module:RegisterAction(name: string, planner: Planner)
	planners[name] = planner
end

function Module:RegisterView(name: string, view: View)
	views[name] = view
end

local function refuse(message: string): Result
	return { Status = "Refused", Message = message }
end

local function runAsync(admin: Player, name: string, plan: Plan): Result
	if not AdminLog.writeAsync(admin, name, plan.Detail) then
		return refuse("Not done: the log could not be saved. Try again")
	end
	const ok, isDone, message = pcall(plan.RunAsync)
	if ok and isDone then
		return { Status = "Done", Message = message }
	end
	const problem = if ok then message else "Something went wrong"
	if not ok then
		warn(`Admin action {name} failed: {isDone}`)
	end
	AdminLog.writeAsync(admin, `{name} failed`, plan.Detail)
	return refuse(problem)
end

--[[
	Client request: an admin action. Yields.
]]
function Module:RequestAction(player: Player, name: unknown, payload: unknown): Result?
	if not Module:IsAdmin(player.UserId) then
		return nil
	end
	const planner = if typeof(name) == "string" then planners[name] else nil
	if not planner or typeof(payload) ~= "table" then
		return refuse("Unknown action")
	elseif not RateLimit.allow(player, "Admin", REQUEST_COOLDOWN) then
		return refuse("Too fast. Try again")
	end
	-- Any newer request drops the one waiting for a yes.
	pending[player] = nil

	const plan, problem = planner(player, payload :: { [any]: unknown })
	if not plan then
		return refuse(problem or "That can't be done")
	elseif not plan.NeedsConfirm then
		return runAsync(player, name :: string, plan)
	end
	const token = HttpService:GenerateGUID(false)
	pending[player] = {
		Token = token,
		Name = name :: string,
		Plan = plan,
		ExpiresAt = os.clock() + CONFIRM_SECONDS,
	}
	return {
		Status = "Confirm",
		Message = plan.Detail,
		Token = token,
		Phrase = plan.Phrase,
	}
end

--[[
	Client request: yes to the action waiting for confirmation. Each token
	works once. Yields.
]]
function Module:RequestConfirm(player: Player, token: unknown, typed: unknown): Result?
	if not Module:IsAdmin(player.UserId) then
		return nil
	end
	const waiting = pending[player]
	if not waiting or waiting.Token ~= token or os.clock() > waiting.ExpiresAt then
		return refuse("This confirmation expired. Start again")
	elseif waiting.Plan.Phrase and waiting.Plan.Phrase ~= typed then
		return refuse(`Type {waiting.Plan.Phrase} to go on`)
	end
	pending[player] = nil
	return runAsync(player, waiting.Name, waiting.Plan)
end

--[[
	Client request: something the panel shows. nil for anyone but an admin.
	Yields.
]]
function Module:RequestView(player: Player, name: unknown, payload: unknown): any
	if
		not Module:IsAdmin(player.UserId)
		or typeof(name) ~= "string"
		or typeof(payload) ~= "table"
		or not views[name]
		or not RateLimit.allow(player, "AdminView", REQUEST_COOLDOWN)
	then
		return nil
	end
	return views[name](player, payload :: { [any]: unknown })
end

function Module:Init()
	Networker.server.new("Admin", Module :: any, {
		Module.RequestAction :: any,
		Module.RequestConfirm,
		Module.RequestView,
	})
	Players.PlayerRemoving:Connect(function(player: Player)
		pending[player] = nil
	end)
end

return Module
