--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Satchel reads its look from attributes on its own module when it is
-- required, so they are set first. Colors follow the BackpackUI design:
-- dark slots, gold outline on the selected one.
const SATCHEL_ATTRIBUTES: { [string]: any } = {
	BackgroundColor3 = Color3.fromRGB(28, 32, 42),
	BackgroundTransparency = 0.1,
	EquipBorderColor3 = Color3.fromRGB(255, 196, 46),
	EquipBorderSizePixel = 4,
	CornerRadius = UDim.new(0, 12),
	FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeColor3 = Color3.new(0, 0, 0),
	TextStrokeTransparency = 0,
	TextSize = 16,
}

local Module = {}

--[[
	The installed Satchel module. pesde puts it under a folder named after its
	version, so it is found by name instead of a fixed path.
]]
local function findSatchelModule(): ModuleScript
	const installed = ReplicatedStorage:WaitForChild("Packages"):WaitForChild(".pesde")
	for _, folder in installed:GetChildren() do
		if string.match(folder.Name, "^ryanlua_satchel@") then
			return folder:WaitForChild("satchel") :: ModuleScript
		end
	end
	error("Satchel is not installed: run pesde install")
end

function Module:Start()
	-- Satchel waits for PlayerGui when it is required.
	task.spawn(function()
		const satchel = findSatchelModule()
		for name, value in SATCHEL_ATTRIBUTES do
			satchel:SetAttribute(name, value)
		end
		-- The module is found at runtime, so its require cannot be typed.
		(require :: any)(satchel)
	end)
end

return Module
