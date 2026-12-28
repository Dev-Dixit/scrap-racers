-- All sounds in one place. The filled-in ones ship inside Roblox itself (content/sounds) and were
-- checked on disk. An empty string is a free slot: paste "rbxassetid://<number>" and it starts working.

return {
	-- filled: built into Roblox
	Wind = "rbxasset://sounds/action_falling.ogg", -- loops, louder with speed
	RamHit = "rbxasset://sounds/impact_explosion_03.mp3",
	CrusherSlam = "rbxasset://sounds/impact_explosion_03.mp3",
	Land = "rbxasset://sounds/action_jump_land.mp3",
	PickupPart = "rbxasset://sounds/action_get_up.mp3",
	Click = "rbxasset://sounds/volume_slider.ogg",
	CountdownBeep = "rbxasset://sounds/volume_slider.ogg",
	Respawn = "rbxasset://sounds/action_jump.mp3",

	-- empty slots
	EngineLoop = "",
	NitroLoop = "",
	DriftLoop = "",
	SawLoop = "",
	CountdownGo = "",
	LapDing = "",
	FinishFanfare = "",
	BuyItem = "",
	LobbyMusic = "",
	RaceMusic = "",
	CanyonAmbience = "",

	-- horns: each one appears in the shop as soon as its slot is filled
	HornBeep = "",
	HornBulb = "",
	HornTruck = "",
	HornBell = "",
	HornGoat = "",
	HornBugle = "",
	HornTrain = "",
	HornSiren = "",
}
