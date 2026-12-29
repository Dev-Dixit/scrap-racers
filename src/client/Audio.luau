-- Plays the sounds listed in Shared.Sounds. Empty slots are simply silent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Audio = {}
local made = {}
local VOLUME = Config.Volume
local CUT = Config.SoundCut
local MUSIC = { "LobbyMusic", "RaceMusic" }

local function get(name)
	local sound = made[name]
	if sound == nil then
		local id = Sounds[name]
		if id and id ~= "" then
			sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = type(id) == "number" and "rbxassetid://" .. id or id
			sound.Volume = VOLUME[name] or 0.5
			if CUT[name] then
				local part = NumberRange.new(CUT[name][1], CUT[name][2])
				sound.PlaybackRegionsEnabled = true
				sound.PlaybackRegion, sound.LoopRegion = part, part
			end
			sound.Parent = SoundService
		else
			sound = false
		end
		made[name] = sound
	end
	return sound
end

local function start(name, sound)
	sound.TimePosition = CUT[name] and CUT[name][1] or 0
	sound:Play()
end

-- volume is a share of the one in Config
function Audio.play(name, volume, speed)
	local sound = get(name)
	if sound then
		sound.Volume = (VOLUME[name] or 0.5) * (volume or 1)
		sound.PlaybackSpeed = speed or 1
		start(name, sound)
	end
end

-- keeps a loop running at this share of its volume; zero stops it
function Audio.loop(name, volume, speed)
	local sound = get(name)
	if not sound then
		return
	end
	if volume <= 0.02 then
		if sound.IsPlaying then
			sound:Stop()
		end
		return
	end
	sound.Looped = true
	sound.Volume = (VOLUME[name] or 0.5) * volume
	sound.PlaybackSpeed = speed or 1
	if not sound.IsPlaying then
		start(name, sound)
	end
end

-- one piece of music at a time; the other one stops even if this slot is empty
function Audio.music(name)
	for _, other in MUSIC do
		Audio.loop(other, other == name and 1 or 0)
	end
end

-- everything that belongs to a moving car
function Audio.stopLoops()
	for _, name in { "Wind", "EngineLoop", "NitroLoop", "DriftLoop", "SawLoop" } do
		Audio.loop(name, 0)
	end
end

-- fetch them all now, so that the first GO! does not wait for a download
for name in Sounds do
	get(name)
end

return Audio
