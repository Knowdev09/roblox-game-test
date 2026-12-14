--!strict

--[[
	A stand-in for a player's saved data, with the DataServiceTyped calls the
	game uses: call a path with nothing to read it, with a value to set it,
	and with nil to remove it.
]]

local function node(read: () -> any, write: (value: any) -> ()): any
	return setmetatable({}, {
		__index = function(_, key: any)
			return node(function()
				const parent = read()
				return if typeof(parent) == "table" then parent[key] else nil
			end, function(value)
				const parent = table.clone(read())
				parent[key] = value
				write(parent)
			end)
		end,
		__call = function(_, ...: any)
			if select("#", ...) == 0 then
				return read()
			end
			write((...))
			return nil
		end,
	})
end

local Module = {}

function Module.new(saved: { [string]: any }): any
	local current = saved
	return node(function()
		return current
	end, function(value)
		current = value
	end)
end

return Module
