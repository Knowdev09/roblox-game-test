--!strict

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const SoundClientService = require("../SystemPackage/SoundClientService")

const SoundConfig = require("./SoundConfig")

local Module = {}

function Module:Init()
	for key, cue in SoundConfig.Cues do
		SoundClientService:RegisterCue(key, cue)
	end
end

function Module:Start()
	-- Music and effects follow the player's Settings toggles.
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		local function apply()
			SoundClientService:SetEffectsEnabled(data.Settings.SoundEffects())
			SoundClientService:SetMusicEnabled(data.Settings.Music())
		end
		apply()
		SoundClientService:SetMusic(SoundConfig.Music.SoundIds, SoundConfig.Music.Volume)
		data.Settings.Changed(apply)
	end)
end

return Module
