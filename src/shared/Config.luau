-- Every tuning number in Scrap Racers lives here. Change a value, rebuild, play.
-- Distances are studs, speeds are studs per second, times are seconds.

local Config = {}

Config.Match = {
	MaxCars = 8,
	Laps = 3,
	LobbyTime = 25, -- garage time when several players are waiting; solo players can start at once
	CountdownTime = 4,
	ResultsTime = 12,
	FinishGrace = 40, -- once the first human finishes, others get this long
	MaxRaceTime = 420,
	Checkpoints = 12, -- per lap, checkpoint 1 is the finish line
	JoinLapsLeft = 1, -- a bot's car can be taken over while it has at least this many laps to go
	JoinDelay = 3, -- seconds to get ready before the wheel is yours
}

Config.Net = {
	StepsPerSecond = 60,
	SnapshotEvery = 3, -- sim steps between snapshots (3 = 20 per second)
	MaxQueuedInputs = 8,
	InputRedundancy = 6, -- each packet repeats this many past inputs, so lost packets do not matter
	ActionsPerSecond = 6,
	ActionBurst = 12,
	InputPacketsPerSecond = 90,
	InputPacketBurst = 180,
}

Config.Car = {
	TopSpeed = 96,
	MaxSpeed = 165, -- nothing goes faster than this, whatever is fitted
	Accel = 62,
	Brake = 120,
	Coast = 14,
	ReverseSpeed = 34,
	ReverseAccel = 50,
	TurnRate = 1.25, -- radians per second at full lock
	TurnResponse = 9,
	HighSpeedTurn = 0.72, -- share of turn rate left at top speed
	Grip = 8.5, -- how fast sideways slip dies
	SlipToSpeed = 0.85, -- slip energy that is turned back into forward speed
	Gravity = 96,
	StickHeight = 1.4,
	AirTurn = 0.45,
	Radius = 4.4, -- each car is two circles of this radius
	CircleOffset = 3.4,
	HalfWidth = 4.2,
	RideHeight = 2.0,
	SandSpeed = 0.8, -- top speed share on sand
	SandGrip = 0.72,
	WallBounce = 0.25,
	WallScrub = 0.9,
	WallAlign = 3.2,
}

Config.Drift = {
	MinSpeed = 34,
	EndSpeed = 22,
	Grip = 2.3,
	TurnBonus = 1.5,
	BaseTurn = 0.34, -- the car keeps turning into the drift by itself
	ChargeTime = 0.75, -- drift this long to earn a boost on release
	BoostSpeed = 20,
	NitroPerSecond = 11,
}

Config.Nitro = {
	Capacity = 100,
	StartAmount = 45,
	Burn = 34, -- per second
	Regen = 2.6,
	SpeedBonus = 1.32,
	Accel = 70,
}

Config.Reset = {
	StuckSpeed = 7,
	StuckTime = 1.4,
	FallDepth = 26, -- this far under the road counts as fallen
	FlipTime = 1.5, -- a flipped car slides on its roof this long
	FallTime = 0.7,
	CrushTime = 1.2,
	RespawnSpeed = 58,
	SafeTime = 1.6, -- ghost time after a reset
	ManualCooldown = 4,
	-- pressing reset yourself: a pause and a slow roll, so it rescues but never pays
	ManualTime = 0.8,
	ManualSpeed = 24,
	ManualSafe = 0.6,
}

Config.Ram = {
	MinImpact = 17, -- closing speed needed to knock a part off
	FlipImpact = 70, -- closing speed that flips a rival over
	Bounce = 0.45,
	SafeTime = 3, -- after losing a part
	AttackerNitro = 14,
	AttackerKeeps = 0.75, -- share of the impulse the attacker feels
	FrontCone = 0.5, -- how directly the nose must point at the rival (cosine)
	SawTime = 0.45, -- contact time for the saw to cut a part loose
	SawRange = 2.4,
	ShoveSpin = 1.1,
}

-- Effects of each part. Numbers multiply the bare buggy unless noted.
Config.PartStats = {
	V8 = { Accel = 1.45, TopSpeed = 1.07 },
	Turbine = { Accel = 0.78, TopSpeed = 1.13 },
	Rocket = { Accel = 1.1, TopSpeed = 1.02, NitroSpeed = 1.13, NitroAccel = 1.7 },
	OffRoad = { Accel = 1.06, SandImmune = true, Grip = 1.08, WallSoft = true },
	Slick = { TopSpeed = 1.05, Grip = 1.5, TurnRate = 1.12, SandSpeed = 0.88 },
	Spiked = { Grip = 1.2, RamPower = 1.15, SideRam = true, TopSpeed = 1.01 },
	RamPlate = { RamPower = 1.6, Recoil = 0.5 },
	Plough = { Shove = 2.1, PickupRadius = 5, RamPower = 1.1, Recoil = 0.6 },
	Saw = { Saw = true, RamPower = 1.05 },
	Armour = { RamResist = 1.45, TopSpeed = 0.99, Recoil = 0.8 },
	NitroTank = { NitroCapacity = 1.9, NitroRegen = 2.4 },
	Magnet = { MagnetRadius = 30 },
}

Config.Pickups = {
	Radius = 7,
	Respawn = 7,
	DropLife = 22,
	DropGrabDelay = 0.7,
	DropForward = 24,
	MaxDrops = 24,
	FullLoadoutNitro = 28,
	ReplaceNitro = 15,
	Height = 4,
}

Config.Crushers = {
	Cycle = 4.2,
	Warn = 0.7,
	Drop = 0.16,
	Hold = 0.7,
	Lift = 0.9,
	OpenHeight = 27,
	SafeHeight = 9, -- a car fits underneath above this
	HalfLength = 13,
}

Config.Jump = {
	PadSpeed = 112, -- launch pads push slow cars up to this
	PadAccel = 150,
	MinPadEntry = 12,
}

Config.Bots = {
	LookaheadBase = 26,
	LookaheadPerSpeed = 0.42,
	CornerGrip = 118, -- higher = faster corner entry
	AvoidDistance = 38,
	RamDistance = 75,
	CatchUp = 0.07, -- most speed a trailing bot can gain
	SlowDown = 0.09, -- most speed a leading bot can lose
	BalanceDistance = 700,
	BaseSkill = 0.965, -- overall bot speed
	WinStreakStep = 0.012, -- bots speed up a little after a player wins, slow down after a loss
	WinStreakMax = 0.04,
	MistakeGap = { 7, 18 },
	MistakeTime = { 0.25, 0.7 },
}

-- aggression, nitro use, scrap hunting, shortcut risk, drift love, corner care, mistake rate: all 0..1
Config.BotStyles = {
	{ Name = "Bruiser", Aggression = 1.0, Nitro = 0.6, Scrap = 0.4, Risk = 0.45, Drift = 0.3, Care = 0.55, Mistakes = 0.5 },
	{ Name = "Rocketeer", Aggression = 0.2, Nitro = 1.0, Scrap = 0.35, Risk = 0.6, Drift = 0.5, Care = 0.45, Mistakes = 0.7 },
	{ Name = "Magpie", Aggression = 0.3, Nitro = 0.4, Scrap = 1.0, Risk = 0.2, Drift = 0.4, Care = 0.7, Mistakes = 0.4 },
	{ Name = "Slider", Aggression = 0.35, Nitro = 0.7, Scrap = 0.5, Risk = 0.4, Drift = 1.0, Care = 0.5, Mistakes = 0.5 },
	{ Name = "Steady", Aggression = 0.15, Nitro = 0.5, Scrap = 0.5, Risk = 0.05, Drift = 0.2, Care = 1.0, Mistakes = 0.1 },
	{ Name = "Daredevil", Aggression = 0.6, Nitro = 0.9, Scrap = 0.4, Risk = 1.0, Drift = 0.7, Care = 0.3, Mistakes = 1.0 },
	{ Name = "Vulture", Aggression = 0.8, Nitro = 0.5, Scrap = 0.9, Risk = 0.3, Drift = 0.4, Care = 0.6, Mistakes = 0.4 },
}
Config.BotNames = {
	"Rusty Nell", "Clank", "Dusty Pete", "Sprocket", "Mama Diesel", "Boltz", "Tin Tony", "Grit",
	"Wrenchy", "Lady Lugnut", "Old Smokey", "Pip Piston", "Axle Annie", "Crank", "Scraps", "Gasket Gus",
}

Config.Rewards = {
	Finish = { 120, 95, 80, 68, 58, 50, 44, 40 }, -- by position
	DidNotFinish = 15,
	PerSteal = 6, -- for each part you knock off
	MaxStealBonus = 60,
	BestLapBonus = 20,
	FirstRaceBonus = 60,
	StartingScrap = 50,
}

-- Scrap for coming back each day; the last number repeats. A missed day starts over. Days change at 00:00 UTC.
Config.Daily = { Rewards = { 20, 25, 30, 35, 40, 50, 75 } }

-- Paste the badge ids from the Creator Hub over the zeros. A badge with Id 0 is skipped.
-- Stat is a field of the saved profile.
Config.Badges = {
	{ Name = "First race", Id = 0, Stat = "races", AtLeast = 1 },
	{ Name = "First win", Id = 0, Stat = "wins", AtLeast = 1 },
	{ Name = "Ten wins", Id = 0, Stat = "wins", AtLeast = 10 },
	{ Name = "Scrap thief", Id = 0, Stat = "steals", AtLeast = 25 },
	{ Name = "Fast lap", Id = 0, Stat = "bestLap", AtMost = 48 },
	{ Name = "Regular", Id = 0, Stat = "dailyStreak", AtLeast = 7 },
}

Config.Boards = {
	WinsStore = "ScrapRacersWins_v1",
	LapsStore = "ScrapRacersBestLap_v1",
	Size = 10,
	RefreshEvery = 90,
}

Config.Tutorial = {
	StepTime = 45, -- a lesson that is not finished by then makes way for the next
	NitroTime = 0.6, -- how long nitro must burn
}

Config.Shop = {
	Paint = {
		{ Id = "Rust", Name = "Rust Bucket", Price = 0, Color = { 178, 84, 40 } },
		{ Id = "Teal", Name = "Oasis Teal", Price = 60, Color = { 40, 150, 150 } },
		{ Id = "Bone", Name = "Bleached Bone", Price = 60, Color = { 226, 214, 186 } },
		{ Id = "Crimson", Name = "Canyon Crimson", Price = 100, Color = { 170, 32, 38 } },
		{ Id = "Cobalt", Name = "Night Shift", Price = 100, Color = { 42, 70, 160 } },
		{ Id = "Moss", Name = "Barrel Moss", Price = 140, Color = { 92, 120, 52 } },
		{ Id = "Plum", Name = "Dusk Plum", Price = 180, Color = { 116, 54, 128 } },
		{ Id = "Coal", Name = "Coal Dust", Price = 240, Color = { 38, 36, 40 } },
		{ Id = "Copper", Name = "Polished Copper", Price = 400, Color = { 205, 118, 70 }, Shiny = true },
	},
	Trail = {
		{ Id = "None", Name = "Plain Dust", Price = 0, Color = { 214, 160, 110 } },
		{ Id = "Ember", Name = "Embers", Price = 80, Color = { 255, 110, 40 } },
		{ Id = "Mint", Name = "Mint Haze", Price = 120, Color = { 120, 240, 200 } },
		{ Id = "Violet", Name = "Violet Smoke", Price = 160, Color = { 180, 100, 255 } },
		{ Id = "Ice", Name = "Cold Chrome", Price = 220, Color = { 170, 220, 255 } },
		{ Id = "Rose", Name = "Rose Flare", Price = 300, Color = { 255, 80, 140 } },
	},
	-- Starting parts are bought once; you may equip one of them
	StartPartPrice = {
		V8 = 200, Turbine = 220, Rocket = 260,
		OffRoad = 150, Slick = 200, Spiked = 180,
		RamPlate = 220, Plough = 180, Saw = 260,
		Armour = 200, NitroTank = 180, Magnet = 160,
	},
}

Config.Saving = {
	StoreName = "ScrapRacersProfiles_v1",
	Retries = 3, -- tries per save; loading never gives up
	RetryDelay = 1.5, -- grows with every failed try
	MaxRetryDelay = 10,
	AutosaveEvery = 60, -- also renews the lock
	LockTime = 180, -- a crashed server's lock runs out after this; must be well above AutosaveEvery
	CloseWait = 27, -- Roblox stops a closing server after 30 seconds
	SchemaVersion = 1,
}

Config.Track = {
	Scale = 1.2, -- stretches the circuit: 1.2 is about a 60 second lap
	HalfWidth = 24, -- road is 48 wide: four cars side by side
	ShortcutHalfWidth = 15,
	SampleSpacing = 16,
	SandFrom = 0.8, -- outer share of the road that counts as sand
}

Config.Camera = {
	Distance = 23,
	Height = 9.5,
	LookAhead = 14,
	LookHeight = 4,
	Fov = 72,
	FovSpeed = 16,
	FovNitro = 10,
	Follow = 8,
	Shake = 0.7,
}

-- Light. The track keeps the values set in default.project.json; the garage is seen from up close
-- under its own lamps, so while the player is in there everything is turned down.
Config.Look = {
	Garage = { ExposureCompensation = -0.15, Brightness = 2, BloomIntensity = 0.15, BloomThreshold = 2.4 },
	GarageLamp = { Brightness = 1.2, Range = 36 },
	ChatWidth = 475, -- Roblox's own chat window, in pixels at scale 1
	ChatScale = 0.85, -- size of Roblox's chat window, so it fits between our panels
}

-- Loudness of every sound, 0..1. The sounds themselves are chosen in Sounds.luau.
Config.Volume = {
	Wind = 0.35, EngineLoop = 0.45, NitroLoop = 0.5, DriftLoop = 0.4, SawLoop = 0.35,
	RamHit = 0.6, CrusherSlam = 0.5, Land = 0.5, PickupPart = 0.5, Respawn = 0.4,
	CountdownBeep = 0.9, CountdownGo = 0.8, LapDing = 0.6, FinishFanfare = 0.7,
	Click = 0.5, BuyItem = 0.6,
	LobbyMusic = 0.3, RaceMusic = 0.3, CanyonAmbience = 0.25,
}
Config.SawHearing = 90 -- studs at which a rival's saw fades out

Config.World = {
	Seed = 7319,
	Voxel = 4,
	CliffStart = 92, -- distance outside the track where cliffs begin
	CliffHeight = 230,
	ScatterMin = 16, -- gap between roadside groups
	ScatterMax = 52,
	Tumbleweeds = 7,
	Birds = 9,
}

return Config
