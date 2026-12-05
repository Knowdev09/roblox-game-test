--!strict

const DataServiceTyped = require("@game/ReplicatedStorage/Packages/DataServiceTyped")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const DataTemplate = require("../Implementation/DataTemplate")

type Data = DataTemplate.Data
type DataValue = DataServiceTyped.Value<Data>

local Module = {}

local data: DataValue? = nil
const loaded = Signal.new()

function Module:Start()
	-- Creating the client yields until the server sends this player's data.
	task.spawn(function()
		data = DataServiceTyped({ template = DataTemplate }).client
		loaded:Fire()
	end)
end

--[[
	Returns this player's data, waiting for it to arrive first. It mirrors the
	server's copy, so read it here and change it on the server.
]]
function Module:WaitForDataAsync(): DataValue
	if not data then
		loaded:Wait()
	end
	return data :: DataValue
end

return Module
