--!strict

const RunService = game:GetService("RunService")
const SoundService = game:GetService("SoundService")

export type Cue = {
	SoundId: string,
	Volume: number?,
	PlaybackSpeed: number?,
}

local Module = {}

const cues: { [string]: Cue } = {}
const cachedSounds: { [string]: Sound? } = {}
const holdCounts: { [string]: number? } = {}
local cacheFolder: Folder? = nil
local music: Sound? = nil
local areEffectsEnabled = true
local isMusicEnabled = true

local function getCacheFolder(): Folder
	if not cacheFolder then
		const folder = Instance.new("Folder")
		folder.Name = "SoundCache"
		folder.Parent = SoundService
		cacheFolder = folder
	end
	return cacheFolder :: Folder
end

--[[
	Keeps soundId cached until the returned release is called, so plays start
	at once instead of loading the asset when cued. Holds are counted, so
	holders of the same sound share one copy. Releasing twice is harmless.
]]
function Module:HoldSound(soundId: string): () -> ()
	if not RunService:IsRunning() then
		return function() end
	end

	holdCounts[soundId] = (holdCounts[soundId] or 0) + 1
	if not cachedSounds[soundId] then
		const sound = Instance.new("Sound")
		sound.SoundId = soundId
		sound.Parent = getCacheFolder()
		cachedSounds[soundId] = sound
	end

	local isReleased = false
	return function()
		if isReleased then
			return
		end
		isReleased = true
		const count = (holdCounts[soundId] or 1) - 1
		holdCounts[soundId] = if count > 0 then count else nil
		if count > 0 then
			return
		end
		-- Deferred, so a release followed at once by a new hold keeps the copy.
		task.defer(function()
			if holdCounts[soundId] then
				return
			end
			const sound = cachedSounds[soundId]
			cachedSounds[soundId] = nil
			if sound then
				sound:Destroy()
			end
		end)
	end
end

--[[
	Names a sound effect so systems play it by key. A cue can sound at any
	moment, so its sound stays cached for the whole session.
]]
function Module:RegisterCue(key: string, cue: Cue)
	cues[key] = cue
	Module:HoldSound(cue.SoundId)
end

--[[
	Plays a cue's sound effect, unless the player turned sound effects off.
	Unknown keys play nothing.
]]
function Module:Play(key: string)
	const cue = cues[key]
	const cached = cue and cachedSounds[cue.SoundId]
	if not areEffectsEnabled or not cue or not cached then
		return
	end
	const sound = cached:Clone()
	sound.Volume = cue.Volume or 0.5
	sound.PlaybackSpeed = cue.PlaybackSpeed or 1
	sound.Parent = getCacheFolder()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

function Module:SetEffectsEnabled(isEnabled: boolean)
	areEffectsEnabled = isEnabled
end

--[[
	Plays soundIds as background music, one after another and around again,
	while music is on.
]]
function Module:SetMusic(soundIds: { string }, volume: number)
	if not RunService:IsRunning() or #soundIds == 0 then
		return
	end
	if music then
		music:Destroy()
	end
	const sound = Instance.new("Sound")
	sound.Name = "Music"
	sound.Looped = #soundIds == 1
	sound.Volume = volume
	sound.SoundId = soundIds[1]
	sound.Parent = SoundService
	music = sound

	local trackIndex = 1
	sound.Ended:Connect(function()
		trackIndex = trackIndex % #soundIds + 1
		sound.SoundId = soundIds[trackIndex]
		-- Changing SoundId keeps the old position, which can end the next track at once.
		sound.TimePosition = 0
		sound:Play()
	end)
	if isMusicEnabled then
		sound:Play()
	end
end

function Module:SetMusicEnabled(isEnabled: boolean)
	isMusicEnabled = isEnabled
	if not music then
		return
	end
	if isEnabled then
		music:Resume()
	else
		music:Pause()
	end
end

return Module
