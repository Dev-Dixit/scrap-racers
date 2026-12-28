-- Plays the sounds listed in Shared.Sounds. Empty slots are simply silent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Audio = {}
local made = {}

local VOLUME = {
	Wind = 0, RamHit = 0.6, CrusherSlam = 0.5, Land = 0.5, PickupPart = 0.5, Click = 0.5, CountdownBeep = 0.9, Respawn = 0.4,
	EngineLoop = 0.35, NitroLoop = 0.5, DriftLoop = 0.4, SawLoop = 0.35, LobbyMusic = 0.3, RaceMusic = 0.3, CanyonAmbience = 0.25,
}

local function get(name)
	local sound = made[name]
	if sound == nil then
		local id = Sounds[name]
		if id and id ~= "" then
			sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = id
			sound.Volume = VOLUME[name] or 0.5
			sound.Parent = SoundService
		else
			sound = false
		end
		made[name] = sound
	end
	return sound
end

function Audio.play(name, volume, speed)
	local sound = get(name)
	if sound then
		sound.Volume = (VOLUME[name] or 0.5) * (volume or 1)
		sound.PlaybackSpeed = speed or 1
		sound.TimePosition = 0
		sound:Play()
	end
end

-- keeps a loop running at this level; zero stops it
function Audio.loop(name, volume, speed)
	local sound = get(name)
	if not sound then
		return
	end
	if volume <= 0.01 then
		if sound.IsPlaying then
			sound:Stop()
		end
		return
	end
	sound.Looped = true
	sound.Volume = volume
	sound.PlaybackSpeed = speed or 1
	if not sound.IsPlaying then
		sound:Play()
	end
end

function Audio.stopLoops()
	for _, name in { "Wind", "EngineLoop", "NitroLoop", "DriftLoop", "SawLoop" } do
		Audio.loop(name, 0)
	end
end

return Audio
