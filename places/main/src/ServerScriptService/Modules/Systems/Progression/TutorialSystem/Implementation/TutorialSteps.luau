--!strict

--[[
	The tutorial's steps: what finishes each, for the server, and what the
	player should do next in it, for the client.
]]

const FactorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySharedService"
)
const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)

const DESK_COUNT = FactorySharedService.DeskCount
const STAFF_COUNT = DESK_COUNT + 1
const BUILD, RIDE, SHIP, HIRE, EARN, AUTOMATE, MANAGE = 1, 2, 3, 4, 5, 6, 7

export type Facts = {
	Rebirths: number,
	IsBuilt: boolean,
	TotalEarned: number,
	-- As FactorySystem saves it: "2/Worker1" to true.
	Hired: { [string]: boolean },
	-- Whether a manager works on any floor.
	HasManager: boolean,
	-- What the player just did, and on what.
	Action: string?,
	Argument: unknown,
}

export type View = {
	-- The floor the player is on. 1 is the headquarters.
	Floor: number,
	Cash: number,
	TotalEarned: number,
	-- What they carry: "Part", a brainrot's entry key, or nil.
	Carried: string?,
	-- The state of each desk on the floor, and whether a brainrot is finished.
	Desks: { string },
	HasFinished: boolean,
	-- Who works on the floor: "Worker1" to "Worker4" and "Carrier".
	Hired: { [string]: boolean },
}

--[[
	Where the player should go: "StartButton", "Elevator", "Toolbox",
	"Desk1" to "Desk4", "Assembly", "Belt", "Manager" (the floor's manager
	spot), or the hire button "Worker1" to "Worker4" and "Carrier".
]]
export type Guide = { Text: string, Progress: number, Target: string? }

local Module = {}

Module.Count = MANAGE
-- The manager the last step gives, to put on a floor.
Module.ManagerKey = "TungTung"
-- Cash to earn in step 5, from the design.
Module.EarnGoal = 1_000

const STAFF = { "Worker1", "Worker2", "Worker3", "Worker4", "Carrier" }

local function isAnyFloorStaffed(hired: { [string]: boolean }): boolean
	const counts: { [string]: number? } = {}
	for key, isHired in hired do
		const floor = string.match(key, "^%d+")
		if isHired and floor then
			const count = (counts[floor] or 0) + 1
			counts[floor] = count
			if count == STAFF_COUNT then
				return true
			end
		end
	end
	return false
end

--[[
	Whether a step is done. A player who rebirthed knows all of it.
]]
function Module.isDone(step: number, facts: Facts): boolean
	if facts.Rebirths > 0 then
		return true
	elseif step == BUILD then
		return facts.IsBuilt
	elseif step == RIDE then
		return facts.Action == "GoToFloor" and facts.Argument == FactorySharedService.FirstFloor
	elseif step == SHIP then
		-- A staffed floor leaves nothing to craft by hand.
		return facts.Action == "Ship" or isAnyFloorStaffed(facts.Hired)
	elseif step == HIRE then
		return next(facts.Hired) ~= nil
	elseif step == EARN then
		return facts.TotalEarned >= Module.EarnGoal
	elseif step == AUTOMATE then
		return isAnyFloorStaffed(facts.Hired)
	elseif step == MANAGE then
		return facts.HasManager
	end
	return false
end

-- The next thing to do to make a brainrot by hand.
local function guideCraft(view: View): Guide
	if view.Carried == FactorySharedService.CarriedPart then
		const desk = table.find(view.Desks, "Empty")
		return if desk
			then { Text = "Put the part on this desk!", Progress = 0.1, Target = `Desk{desk}` }
			else {
				Text = "Every desk has a part. Put it back!",
				Progress = 0.1,
				Target = "Toolbox",
			}
	elseif view.Carried then
		return { Text = "Put the brainrot on the conveyor!", Progress = 0.9, Target = "Belt" }
	elseif view.HasFinished then
		return { Text = "Take the finished brainrot!", Progress = 0.75, Target = "Assembly" }
	end
	local doneCount = 0
	for _, state in view.Desks do
		if state == "Done" then
			doneCount += 1
		end
	end
	const progress = 0.15 * doneCount
	const material = table.find(view.Desks, "Material")
	if material then
		return { Text = "Craft the part!", Progress = progress, Target = `Desk{material}` }
	elseif table.find(view.Desks, "Empty") then
		return {
			Text = `Bring a part to each desk! {doneCount} / {DESK_COUNT}`,
			Progress = progress,
			Target = "Toolbox",
		}
	end
	return { Text = "Almost finished...", Progress = progress, Target = "Assembly" }
end

-- The cheapest one still to hire on the floor, and their price.
local function nextStaff(view: View): (string?, number)
	for _, name in STAFF do
		if not view.Hired[name] then
			return name, FactorySharedService.getStaffPrice(view.Floor, name) or 0
		end
	end
	return nil, 0
end

--[[
	The HUD parts a step shows (see InterfaceClientService:SetHudFocus): only
	what it teaches. Cash from the start, and from crafting on the hotbar with
	the level bar, since sales give experience.
]]
function Module.hudParts(step: number): { string }
	return if step < SHIP then { "Currencies" } else { "Currencies", "Hotbar" }
end

--[[
	What the player should do now in a step.
]]
function Module.getGuide(step: number, view: View): Guide
	if step == BUILD then
		return {
			Text = "Step on the green button to build!",
			Progress = 0,
			Target = "StartButton",
		}
	elseif step == EARN then
		const staff, price = nextStaff(view)
		const canHire = staff ~= nil
			and view.Floor >= FactorySharedService.FirstFloor
			and view.Cash >= price
		return {
			Text = `Earn {InterfaceFormat.formatCash(Module.EarnGoal)}! Workers make it faster.`,
			Progress = math.clamp(view.TotalEarned / Module.EarnGoal, 0, 1),
			Target = if canHire then staff else nil,
		}
	elseif step == RIDE or view.Floor < FactorySharedService.FirstFloor then
		return {
			Text = `Take the elevator to Floor {FactorySharedService.FirstFloor}!`,
			Progress = 0,
			Target = "Elevator",
		}
	elseif step == SHIP then
		return guideCraft(view)
	elseif step == MANAGE then
		return { Text = "Put your manager Tung Tung to work!", Progress = 0, Target = "Manager" }
	end

	const staff, price = nextStaff(view)
	const isFirst = step == HIRE
	if view.Cash >= price then
		return {
			Text = if isFirst
				then "Step on the button to hire a worker!"
				else "Hire all 4 workers and the carrier!",
			Progress = if isFirst then 1 else (table.find(STAFF, staff or "") or 1) / STAFF_COUNT,
			Target = staff,
		}
	end
	return {
		Text = `Sell brainrots to get {InterfaceFormat.formatCash(price)}!`,
		Progress = math.clamp(view.Cash / price, 0, 1),
		Target = if isFirst then guideCraft(view).Target else nil,
	}
end

return Module
