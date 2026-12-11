--!nocheck
-- getfenv and setfenv are the only way to give a loaded chunk its own require.
--!nolint DeprecatedApi

--[[
	Loads game modules fresh for a Hoarcekat story. Hoarcekat's own require
	resolves "@game/..." from the requiring script instead of from game, so
	every game module fails under it; this loader handles "@game/", "@self/",
	"./" and "../" the way Roblox does, and module instances.

	Each story load gets a fresh loader, so edits show after reselecting the
	story.
]]

local cache: { [ModuleScript]: any } = {}
local environment = getfenv(1)

local function resolve(path: string, from: Instance): ModuleScript
	local current: Instance?
	local rest: string
	if string.sub(path, 1, 6) == "@game/" then
		current, rest = game, string.sub(path, 7)
	elseif string.sub(path, 1, 6) == "@self/" then
		current, rest = from, string.sub(path, 7)
	elseif string.sub(path, 1, 2) == "./" then
		current, rest = from.Parent, string.sub(path, 3)
	elseif string.sub(path, 1, 3) == "../" then
		current, rest = from.Parent and from.Parent.Parent, string.sub(path, 4)
	else
		error(`Can't resolve require "{path}" from {from:GetFullName()}`)
	end

	for _, segment in string.split(rest, "/") do
		if not current then
			break
		end
		current = if segment == ".." then current.Parent else current:FindFirstChild(segment)
	end
	if not current or not current:IsA("ModuleScript") then
		error(`Can't find module "{path}" from {from:GetFullName()}`)
	end
	return current
end

local function load(module: ModuleScript): any
	if cache[module] ~= nil then
		return cache[module]
	end

	local chunk, parseError = loadstring(module.Source, module:GetFullName())
	if not chunk then
		error(`Could not parse {module:GetFullName()}: {parseError}`)
	end
	setfenv(
		chunk,
		setmetatable({
			script = module,
			require = function(target: ModuleScript | string)
				return load(if typeof(target) == "string" then resolve(target, module) else target)
			end,
		}, { __index = environment })
	)

	local result = chunk()
	cache[module] = result
	return result
end

--[[
	Requires a module by its "@game/..." path, with every module it requires
	loaded fresh too.
]]
return function(path: string): any
	return load(resolve(path, game))
end
