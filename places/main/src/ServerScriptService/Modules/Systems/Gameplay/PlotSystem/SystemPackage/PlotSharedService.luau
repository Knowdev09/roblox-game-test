--!strict

--[[
	Which plot belongs to whom. A plot is a model in Workspace.Map.Plots with a
	PlotId attribute; its owner carries the same number as an attribute.
]]

const PLOT_ATTRIBUTE = "PlotId"

local Module = {}
Module.__index = Module

Module.PlotAttribute = PLOT_ATTRIBUTE

--[[
	Every plot by its number. Empty in a place without a map, and on a client
	before the map arrived.
]]
function Module:GetPlots(): { [number]: Model }
	const plots = {}
	const map = workspace:FindFirstChild("Map")
	const folder = if map then map:FindFirstChild("Plots") else nil
	for _, plot in if folder then folder:GetChildren() else {} do
		const id = plot:GetAttribute(PLOT_ATTRIBUTE)
		if plot:IsA("Model") and typeof(id) == "number" then
			plots[id] = plot
		end
	end
	return plots
end

--[[
	The number of the player's plot, or nil while they have none.
]]
function Module:GetPlotId(player: Player): number?
	return player:GetAttribute(PLOT_ATTRIBUTE) :: number?
end

function Module:GetPlot(player: Player): Model?
	const id = Module:GetPlotId(player)
	return if id then Module:GetPlots()[id] else nil
end

return Module
