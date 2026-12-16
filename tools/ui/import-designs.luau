--!strict

--[[
	Turns the UI designs (.rbxm files exported from the dev place) into Luau
	layout modules that InterfaceLayout renders with vide.

	lune run tools/ui/import-designs <designs folder> [output folder]

	Each <Name>UI.rbxm becomes <Name>.luau. WorldUI.rbxm holds a folder of
	BillboardGui and SurfaceGui templates; each becomes World/<Name>.luau.
	Only properties that differ from Roblox's defaults are written, plus the
	ones vide would otherwise change. Run stylua on the output afterwards.
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local DEFAULT_OUTPUT = "places/main/src/ServerScriptService/Modules/InterfaceLayouts"
-- The kit sheet only shows the shared parts, and codes moved into the Shop;
-- no screen uses either. RollLoopUI bundles designs that also come as their
-- own files.
local SKIPPED_FILES = { "CodesUI.rbxm", "KitUI.rbxm", "RollLoopUI.rbxm" }
-- vide sets its own defaults for these, or lune's database knows no default
-- for them (a list's direction and alignments), so they are written even when
-- they match Roblox's.
local ALWAYS_WRITTEN = {
	"AutoButtonColor",
	"BackgroundColor3",
	"BorderSizePixel",
	"ClearTextOnFocus",
	"FillDirection",
	"FontFace",
	"HorizontalAlignment",
	"PixelsPerStud",
	"ResetOnSpawn",
	"ScrollBarImageColor3",
	"SizingMode",
	"SortOrder",
	"Text",
	"TextColor3",
	"VerticalAlignment",
	"ZIndexBehavior",
}
local SKIPPED_PROPERTIES = {
	-- FontFace replaces it.
	"Font",
	-- Written as Image instead.
	"ImageContent",
	"Image",
	-- The screen code decides whether a ScreenGui shows.
	"Enabled",
}
local SKIPPED_TAGS = { "ReadOnly", "NotScriptable", "Deprecated", "Hidden", "NotReplicated" }

local database = roblox.getReflectionDatabase()

local function formatNumber(value: number): string
	if value == math.floor(value) and math.abs(value) < 1e15 then
		return string.format("%d", value)
	end
	return string.format("%.6g", value)
end

local function formatColor(color: Color3): string
	return `Color3.fromRGB({math.round(color.R * 255)}, {math.round(color.G * 255)}, {math.round(
		color.B * 255
	)})`
end

local function formatValue(value: any): string?
	local valueType = typeof(value)
	if valueType == "number" then
		return formatNumber(value)
	elseif valueType == "boolean" then
		return tostring(value)
	elseif valueType == "string" then
		return string.format("%q", value)
	elseif valueType == "EnumItem" then
		return tostring(value)
	elseif valueType == "Color3" then
		return formatColor(value)
	elseif valueType == "Vector2" then
		return `Vector2.new({formatNumber(value.X)}, {formatNumber(value.Y)})`
	elseif valueType == "Vector3" then
		return `Vector3.new({formatNumber(value.X)}, {formatNumber(value.Y)}, {formatNumber(value.Z)})`
	elseif valueType == "UDim" then
		return `UDim.new({formatNumber(value.Scale)}, {formatNumber(value.Offset)})`
	elseif valueType == "UDim2" then
		local x = value.X
		local y = value.Y
		if x.Scale == 0 and y.Scale == 0 then
			return `UDim2.fromOffset({formatNumber(x.Offset)}, {formatNumber(y.Offset)})`
		elseif x.Offset == 0 and y.Offset == 0 then
			return `UDim2.fromScale({formatNumber(x.Scale)}, {formatNumber(y.Scale)})`
		end
		return `UDim2.new({formatNumber(x.Scale)}, {formatNumber(x.Offset)}, {formatNumber(y.Scale)}, {formatNumber(
			y.Offset
		)})`
	elseif valueType == "Rect" then
		return `Rect.new({formatNumber(value.Min.X)}, {formatNumber(value.Min.Y)}, {formatNumber(
			value.Max.X
		)}, {formatNumber(value.Max.Y)})`
	elseif valueType == "Font" then
		return `Font.new({string.format("%q", value.Family)}, {tostring(value.Weight)}, {tostring(
			value.Style
		)})`
	elseif valueType == "ColorSequence" then
		local points = {}
		for _, keypoint in value.Keypoints do
			table.insert(
				points,
				`ColorSequenceKeypoint.new({formatNumber(keypoint.Time)}, {formatColor(
					keypoint.Value
				)})`
			)
		end
		return `ColorSequence.new(\{ {table.concat(points, ", ")} \})`
	elseif valueType == "NumberSequence" then
		local points = {}
		for _, keypoint in value.Keypoints do
			table.insert(
				points,
				`NumberSequenceKeypoint.new({formatNumber(keypoint.Time)}, {formatNumber(
					keypoint.Value
				)}, {formatNumber(keypoint.Envelope)})`
			)
		end
		return `NumberSequence.new(\{ {table.concat(points, ", ")} \})`
	end
	return nil
end

local function hasSkippedTag(tags: { string }): boolean
	for _, tag in tags do
		if table.find(SKIPPED_TAGS, tag) then
			return true
		end
	end
	return false
end

local function readImage(instance: any): string?
	-- Lune reads the image as a Content value; its text form is
	-- "Content(Uri=rbxassetid://...)".
	local ok, content = pcall(function()
		return instance.ImageContent
	end)
	if not ok or content == nil then
		return nil
	end
	local uri = string.match(tostring(content), "Uri=([^%)]+)")
	return uri
end

local function collectProperties(instance: any): { [string]: string? }
	local class = database:GetClass(instance.ClassName)
	assert(class, "Unknown class in a design")
	local properties: { [string]: string? } = {}
	local current = class
	while current do
		for name, property in current.Properties do
			if table.find(SKIPPED_PROPERTIES, name) or hasSkippedTag(property.Tags) then
				continue
			end
			local ok, value = pcall(function()
				return instance[name]
			end)
			if not ok or value == nil then
				continue
			end
			local default = class.DefaultProperties[name]
			local isAlwaysWritten = table.find(ALWAYS_WRITTEN, name) ~= nil
			if not isAlwaysWritten and (default == nil or value == default) then
				continue
			end
			local formatted = formatValue(value)
			if formatted then
				properties[name] = formatted
			end
		end
		current = if current.Superclass then database:GetClass(current.Superclass) else nil
	end
	if instance:IsA("GuiObject") and instance.BackgroundTransparency == 1 then
		properties.BackgroundColor3 = nil
		properties.BorderColor3 = nil
		properties.BorderSizePixel = nil
	end
	if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
		local image = readImage(instance)
		if image then
			properties.Image = string.format("%q", image)
		end
	end
	return properties
end

local function writeNode(instance: any, indent: string, lines: { string })
	local inner = indent .. "\t"
	table.insert(lines, indent .. "{")
	table.insert(lines, `{inner}ClassName = "{instance.ClassName}",`)
	table.insert(lines, `{inner}Name = {string.format("%q", instance.Name)},`)

	local properties = collectProperties(instance)
	local names = {}
	for name in properties do
		table.insert(names, name)
	end
	table.sort(names)
	table.insert(lines, inner .. "Properties = {")
	for _, name in names do
		table.insert(lines, `{inner}\t{name} = {properties[name]},`)
	end
	table.insert(lines, inner .. "},")

	table.insert(lines, inner .. "Children = {")
	for _, child in instance:GetChildren() do
		writeNode(child, inner .. "\t", lines)
	end
	table.insert(lines, inner .. "},")
	table.insert(lines, indent .. "},")
end

local function writeModule(instance: any, sourceFile: string, outputPath: string)
	local lines = {
		"--!nocheck",
		"",
		`-- Generated by tools/ui/import-designs.luau from {sourceFile}. Do not edit by`,
		"-- hand: change the design and import it again.",
		"",
	}
	local body = {}
	writeNode(instance, "", body)
	-- The root node is the returned value, not a table entry.
	body[#body] = "}"
	body[1] = "return {"
	for _, line in body do
		table.insert(lines, line)
	end
	fs.writeFile(outputPath, table.concat(lines, "\n") .. "\n")
	print(`Wrote {outputPath}`)
end

local designsFolder = process.args[1]
if not designsFolder then
	error("Usage: lune run tools/ui/import-designs <designs folder> [output folder]")
end
local outputFolder = process.args[2] or DEFAULT_OUTPUT

fs.writeDir(outputFolder)
fs.writeDir(`{outputFolder}/World`)

for _, fileName in fs.readDir(designsFolder) do
	if not string.match(fileName, "%.rbxm$") or table.find(SKIPPED_FILES, fileName) then
		continue
	end
	local model = roblox.deserializeModel(fs.readFile(`{designsFolder}/{fileName}`))
	for _, instance in model do
		if instance:IsA("Folder") then
			for _, template in instance:GetChildren() do
				writeModule(template, fileName, `{outputFolder}/World/{template.Name}.luau`)
			end
		else
			local name = string.gsub(instance.Name, "UI$", "")
			writeModule(instance, fileName, `{outputFolder}/{name}.luau`)
		end
	end
end
