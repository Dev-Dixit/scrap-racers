-- The 12 car parts, their slots, and how a loadout turns into driving stats. Pure logic.

local Config = require(script.Parent.Config)

local Catalog = {}

Catalog.Slots = { "Engine", "Wheels", "Front", "Back" }

Catalog.Parts = {
	V8 = { Slot = "Engine", Index = 1, Name = "V8", Hint = "Punchy acceleration" },
	Turbine = { Slot = "Engine", Index = 2, Name = "Turbine", Hint = "Huge top speed, slow start" },
	Rocket = { Slot = "Engine", Index = 3, Name = "Rocket", Hint = "Nitro goes wild" },
	OffRoad = { Slot = "Wheels", Index = 1, Name = "Off-road", Hint = "Sand can't slow you" },
	Slick = { Slot = "Wheels", Index = 2, Name = "Slicks", Hint = "Glued to the road" },
	Spiked = { Slot = "Wheels", Index = 3, Name = "Spikes", Hint = "Side bumps hurt rivals" },
	RamPlate = { Slot = "Front", Index = 1, Name = "Ram plate", Hint = "Rams hit much harder" },
	Plough = { Slot = "Front", Index = 2, Name = "Plough", Hint = "Shoves rivals, scoops scrap" },
	Saw = { Slot = "Front", Index = 3, Name = "Saw", Hint = "Touch rivals to cut parts" },
	Armour = { Slot = "Back", Index = 1, Name = "Armour", Hint = "Harder to hurt" },
	NitroTank = { Slot = "Back", Index = 2, Name = "Nitro tank", Hint = "Nearly double nitro" },
	Magnet = { Slot = "Back", Index = 3, Name = "Magnet", Hint = "Pulls in scrap" },
}

Catalog.BySlot = { Engine = {}, Wheels = {}, Front = {}, Back = {} }
Catalog.Ids = {}
for id, info in Catalog.Parts do
	Catalog.BySlot[info.Slot][info.Index] = id
end
for _, slot in Catalog.Slots do
	for _, id in Catalog.BySlot[slot] do
		table.insert(Catalog.Ids, id)
	end
end
Catalog.IdNumber = {}
for i, id in Catalog.Ids do
	Catalog.IdNumber[id] = i
end

-- A loadout is { Engine = id?, Wheels = id?, Front = id?, Back = id? }. It packs into one byte.
function Catalog.pack(loadout)
	local n = 0
	for i, slot in Catalog.Slots do
		local id = loadout[slot]
		if id then
			n += Catalog.Parts[id].Index * 4 ^ (i - 1)
		end
	end
	return n
end

function Catalog.unpack(n)
	local loadout = {}
	for i, slot in Catalog.Slots do
		local index = math.floor(n / 4 ^ (i - 1)) % 4
		if index > 0 then
			loadout[slot] = Catalog.BySlot[slot][index]
		end
	end
	return loadout
end

local function computeStats(loadout)
	local car, nitro = Config.Car, Config.Nitro
	local stats = {
		TopSpeed = car.TopSpeed,
		Accel = car.Accel,
		TurnRate = car.TurnRate,
		Grip = car.Grip,
		SandSpeed = car.SandSpeed,
		SandGrip = car.SandGrip,
		WallScrub = car.WallScrub,
		NitroCapacity = nitro.Capacity,
		NitroRegen = nitro.Regen,
		NitroSpeed = nitro.SpeedBonus,
		NitroAccel = nitro.Accel,
		RamPower = 1,
		RamResist = 1,
		Recoil = 1,
		Shove = 1,
		PickupRadius = Config.Pickups.Radius,
		MagnetRadius = 0,
		SideRam = false,
		Saw = false,
	}
	for _, slot in Catalog.Slots do
		local id = loadout[slot]
		if id then
			for key, value in Config.PartStats[id] do
				if key == "SandImmune" then
					stats.SandSpeed = 1
					stats.SandGrip = 1
				elseif key == "WallSoft" then
					stats.WallScrub = 0.4
				elseif key == "PickupRadius" then
					stats.PickupRadius += value
				elseif key == "MagnetRadius" or type(value) == "boolean" then
					stats[key] = value
				else
					stats[key] *= value
				end
			end
		end
	end
	return stats
end

local cache = {}
function Catalog.stats(packed)
	local stats = cache[packed]
	if not stats then
		stats = computeStats(Catalog.unpack(packed))
		cache[packed] = stats
	end
	return stats
end

return Catalog
