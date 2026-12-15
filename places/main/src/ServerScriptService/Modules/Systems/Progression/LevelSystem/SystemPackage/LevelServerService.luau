--!strict

const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)

const LevelSharedService = require("./LevelSharedService")

local Module = setmetatable({}, LevelSharedService)

-- Fires with the player and their new level each time they reach one.
Module.Leveled = Signal.new()

function Module:GetLevel(player: Player): number?
	const data = DataServerService:GetData(player)
	return if data then data.Level() else nil
end

--[[
	Gives the player experience, times their rebirth bonus, and levels them up
	as far as it reaches.
]]
function Module:AddExperience(player: Player, amount: number)
	const data = DataServerService:GetData(player)
	if not data or amount <= 0 then
		return
	end
	const rules = Module:GetSettings()
	const before = data.Level()
	const after = Module.addExperience(
		{ Level = before, Experience = data.Experience() },
		amount * Module.getMultiplier(data.Rebirths(), rules),
		rules
	)
	data.Experience(after.Experience)
	if after.Level ~= before then
		data.Level(after.Level)
		Module.Leveled:Fire(player, after.Level)
	end
end

return Module
