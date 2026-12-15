--!strict

--[[
	Tells the player when they reach a new level.
]]

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)

local Module = {}

function Module:Start()
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		local shown = data.Level()
		data.Level.Changed(function(level: number)
			if level > shown then
				InterfaceClientService:Notify("Success", `Level up! You're level {level}`)
			end
			shown = level
		end)
	end)
end

return Module
