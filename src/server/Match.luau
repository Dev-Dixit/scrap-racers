-- One race from countdown to finish. No Roblox services in here, so whole races run in the tests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Track = require(Shared.Track)
local CarSim = require(Shared.CarSim)
local Collide = require(Shared.Collide)
local Crushers = require(Shared.Crushers)
local PartCatalog = require(Shared.PartCatalog)
local Stepper = require(Shared.Stepper)
local Bot = require(script.Parent.Bot)
local Loadout = require(script.Parent.Rules.Loadout)
local RaceRules = require(script.Parent.Rules.RaceRules)

local DT = CarSim.DT
local PICK = Config.Pickups

local Match = {}
Match.__index = Match

local IDLE = { throttle = 0, steer = 0, drift = false, nitro = false, reset = false }

-- entrants: array of { name, human = bool, key = any, startPart = id?, style = table?, getInput = fn? }
-- options: { random = fn, emit = fn(event), botSkill = number }
function Match.new(entrants, options)
	local self = setmetatable({
		tick = 0,
		time = 0,
		phase = "Countdown",
		cars = {},
		pickups = {},
		drops = 0,
		nextPickup = 0,
		random = options.random,
		emit = options.emit or function() end,
		botSkill = options.botSkill or Config.Bots.BaseSkill,
		raceTime = 0,
		firstHumanFinish = nil,
		contacts = {},
	}, Match)

	for i, entrant in entrants do
		local dist, lat = Track.grid(i)
		local parts = {}
		if entrant.startPart and PartCatalog.Parts[entrant.startPart] then
			Loadout.fit(parts, entrant.startPart)
		end
		local racer = RaceRules.newRacer(dist)
		racer.id = i
		table.insert(self.cars, {
			id = i,
			name = entrant.name,
			human = entrant.human == true,
			key = entrant.key,
			getInput = entrant.getInput,
			state = CarSim.new(dist, lat),
			input = IDLE,
			parts = parts,
			loadout = PartCatalog.pack(parts),
			pace = 1,
			racer = racer,
			steals = 0,
			saw = {},
			bot = Bot.new(entrant.style or Config.BotStyles[5], options.random),
			position = i,
			lat = lat,
			driven = 0, -- race time with a player at the wheel
			count = { pickups = 0, drift = 0, boosts = 0, alley = 0 }, -- for the daily goals
		})
	end
	for _, spot in Track.Spots do
		self.nextPickup += 1
		self.pickups[self.nextPickup] = {
			id = self.nextPickup, x = spot.x, y = spot.y, z = spot.z, s = spot.s, lat = spot.lat,
			short = spot.short, active = true, returns = 0,
		}
	end
	return self
end

function Match:car(id)
	return self.cars[id]
end

-- A player left: a bot takes the wheel so the race stays full.
function Match:toBot(key)
	for _, car in self.cars do
		if car.human and car.key == key then
			car.was = key
			car.kept = { steals = car.steals, bestLap = car.racer.bestLap, count = car.count }
			car.count = { pickups = 0, drift = 0, boosts = 0, alley = 0 }
			car.human, car.key, car.getInput = false, nil, nil
			self.emit({ type = "Roster", car = car.id, name = car.name, human = false })
		end
	end
end

-- The car a late joiner would get, or nil: the one they left, or a bot's from the middle of the field.
function Match:freeCar(key)
	if self.phase == "Done" or self.firstHumanFinish then
		return nil
	end
	local limit = (Config.Match.Laps - Config.Match.JoinLapsLeft) * Track.Length
	local list = {}
	for _, car in self.cars do
		local free = not car.human and not car.reserved and not car.racer.finishTime
		if car.was == key then
			return free and car or nil
		elseif free and not car.was and car.state.dist < limit then
			table.insert(list, car)
		end
	end
	table.sort(list, function(a, b)
		return a.position < b.position
	end)
	return list[math.ceil(#list / 2)]
end

-- A player takes the wheel. entrant: { name, key, look, getInput }
function Match:takeOver(car, entrant)
	local kept = car.was == entrant.key and car.kept or {}
	car.reserved, car.was, car.kept = nil, nil, nil
	car.human, car.key, car.name, car.getInput = true, entrant.key, entrant.name, entrant.getInput
	car.steals, car.racer.bestLap = kept.steals or 0, kept.bestLap
	car.count = kept.count or { pickups = 0, drift = 0, boosts = 0, alley = 0 }
	car.mixedLap = self.phase == "Race" -- a bot drove part of this lap
	car.pace = 1
	self.emit({
		type = "Roster", car = car.id, name = car.name, human = true, key = car.key,
		look = entrant.look, steals = car.steals, best = car.racer.bestLap,
	})
end

-- How much of the race so far a player has driven this car, 0..1.
function Match:share(car)
	local total = car.racer.finishTime or self.raceTime
	local share = total > 0 and car.driven / total or 1
	return share > 0.97 and 1 or share
end

-- Everything somebody who opens the race now needs to know.
function Match:picture()
	local picture = { cars = {}, gone = {}, drops = {} }
	for i, car in self.cars do
		local r = car.racer
		picture.cars[i] = { lap = r.lap, best = r.bestLap, steals = car.steals, finishTime = r.finishTime, place = r.finishTime and car.position or nil }
	end
	for id, p in self.pickups do
		if p.part then
			table.insert(picture.drops, { id = id, part = p.part, x = p.x, y = p.y, z = p.z })
		elseif not p.active then
			table.insert(picture.gone, id)
		end
	end
	return picture
end

function Match:setParts(car)
	car.loadout = PartCatalog.pack(car.parts)
	local cap = PartCatalog.stats(car.loadout).NitroCapacity
	car.state.nitro = math.min(car.state.nitro, cap)
end

function Match:dropPart(car, id)
	if self.drops >= PICK.MaxDrops then
		return
	end
	local ahead = car.state.dist + PICK.DropForward + self.random() * 14
	local s = ahead % Track.Length
	if s > Track.GapFrom - 110 and s < Track.GapTo + 25 then
		ahead += Track.GapTo + 40 - s -- never drop loot into the river
	end
	local lat = math.clamp((car.lat or 0) + (self.random() - 0.5) * 18, -17, 17)
	local x, y, z = Track.point(ahead, lat)
	self.nextPickup += 1
	self.drops += 1
	local drop = {
		id = self.nextPickup, x = x, y = y, z = z, s = ahead % Track.Length, lat = lat,
		part = id, active = true, expires = self.time + PICK.DropLife, readyAt = self.time + PICK.DropGrabDelay,
	}
	self.pickups[drop.id] = drop
	self.emit({ type = "Drop", id = drop.id, part = id, x = x, y = y, z = z, from = car.id })
end

-- Takes one part from `victim`. Returns the part, or nil if the car is safe or bare.
function Match:knock(victim, attacker, cause)
	if victim.state.safe > 0 or victim.state.ghost > 0 then
		return nil
	end
	local id = Loadout.knockOff(victim.parts, self.random)
	if not id then
		return nil
	end
	self:setParts(victim)
	victim.state.safe = Config.Ram.SafeTime
	if attacker then
		if not attacker.racer.finishTime then -- after the flag a bot is driving
			attacker.steals += 1
		end
		local cap = PartCatalog.stats(attacker.loadout).NitroCapacity
		attacker.state.nitro = math.min(cap, attacker.state.nitro + Config.Ram.AttackerNitro)
	end
	self.emit({ type = "Knock", victim = victim.id, attacker = attacker and attacker.id, part = id, cause = cause })
	self:dropPart(victim, id)
	return id
end

function Match:onHit(a, b, closing, nx, nz)
	local ca = a.state.vx * nx + a.state.vz * nz
	local cb = b.state.vx * nx + b.state.vz * nz
	-- after the bounce the driver-in still carries more speed along the hit line
	local attacker, victim, ax, az = a, b, nx, nz
	if ca + cb < 0 then
		attacker, victim, ax, az = b, a, -nx, -nz
	end
	self.emit({ type = "Bump", a = a.id, b = b.id, force = closing })
	if attacker.state.mode ~= 0 or victim.state.mode ~= 0 then
		return
	end
	local stats, armour = PartCatalog.stats(attacker.loadout), PartCatalog.stats(victim.loadout)
	if not Collide.canRam(attacker.state, stats, ax, az) then
		return
	end
	local force = closing * stats.RamPower / armour.RamResist
	if force < Config.Ram.MinImpact then
		return
	end
	local wasSafe = victim.state.safe > 0
	self:knock(victim, attacker, "ram")
	if force >= Config.Ram.FlipImpact and not wasSafe then
		CarSim.wreck(victim.state, CarSim.Flipped, Config.Reset.FlipTime)
		victim.state.yawRate = (self.random() < 0.5 and -1 or 1) * 4
		victim.state.safe = math.max(victim.state.safe, Config.Ram.SafeTime)
		self.emit({ type = "Flip", victim = victim.id, attacker = attacker.id })
	end
end

function Match:updateSaws()
	local cars = self.cars
	local reach = 2 * Config.Car.Radius + Config.Ram.SawRange
	for _, car in cars do
		if car.parts.Front == "Saw" and car.state.mode == 0 and car.state.ghost <= 0 then
			for _, other in cars do
				if other ~= car then
					local dist, dx, dz = Collide.contact(car.state, other.state)
					local touching = dist < reach
						and math.abs(car.state.y - other.state.y) < 5
						and dist > 0.01
						and Collide.canRam(car.state, { SideRam = false }, dx / dist, dz / dist)
						and other.state.safe <= 0
						and other.loadout ~= 0
						and Collide.solid(other.state)
					local t = touching and (car.saw[other.id] or 0) + DT or 0
					car.saw[other.id] = t
					if t >= Config.Ram.SawTime then
						car.saw[other.id] = 0
						self:knock(other, car, "saw")
					end
				end
			end
		end
	end
end

function Match:updateCrushers()
	for _, car in self.cars do
		local c = car.state
		if c.short and c.mode == 0 and c.ghost <= 0 then
			local ss = Track.projectShort(c.x, c.z)
			for i, at in Track.Crushers do
				if math.abs(ss - at) < Config.Crushers.HalfLength + 3
					and Crushers.gap(i, self.time) < Config.Crushers.SafeHeight
				then
					self:knock(car, nil, "crusher")
					c.vx, c.vz = 0, 0
					CarSim.wreck(c, CarSim.Crushed, Config.Reset.CrushTime)
					self.emit({ type = "Crush", victim = car.id, crusher = i })
					break
				end
			end
		end
	end
end

function Match:collect(car, pickup)
	local id = pickup.part or Loadout.randomPart(car.parts, self.random)
	local state = car.state
	if id then
		local old = Loadout.fit(car.parts, id)
		self:setParts(car)
		if old then
			local cap = PartCatalog.stats(car.loadout).NitroCapacity
			state.nitro = math.min(cap, state.nitro + PICK.ReplaceNitro)
		end
	else
		local cap = PartCatalog.stats(car.loadout).NitroCapacity
		state.nitro = math.min(cap, state.nitro + PICK.FullLoadoutNitro)
	end
	if not car.racer.finishTime then
		car.count.pickups += 1
	end
	self.emit({ type = "Pickup", id = pickup.id, car = car.id, part = id })
	if pickup.part then
		self.pickups[pickup.id] = nil
		self.drops -= 1
	else
		pickup.active = false
		pickup.returns = self.time + PICK.Respawn
	end
end

function Match:updatePickups()
	for id, pickup in self.pickups do
		if pickup.part and self.time > pickup.expires then
			self.pickups[id] = nil
			self.drops -= 1
			self.emit({ type = "PickupGone", id = id })
		elseif not pickup.active and self.time >= pickup.returns then
			pickup.active = true
			self.emit({ type = "PickupBack", id = id })
		end
	end
	for _, car in self.cars do
		local c = car.state
		if c.mode == 0 and not car.racer.finishTime then
			local stats = PartCatalog.stats(car.loadout)
			local reach = math.max(stats.PickupRadius, stats.MagnetRadius)
			for _, pickup in self.pickups do
				local dx, dz = pickup.x - c.x, pickup.z - c.z
				if dx * dx + dz * dz < reach * reach
					and pickup.active
					and math.abs(pickup.y - c.y) < 9
					and (not pickup.readyAt or self.time >= pickup.readyAt)
				then
					self:collect(car, pickup)
					break
				end
			end
		end
	end
end

function Match:updatePace()
	local lead
	for _, car in self.cars do
		if car.human and not car.racer.finishTime then
			lead = math.max(lead or -math.huge, car.state.dist)
		end
	end
	for i, car in self.cars do
		if car.human then
			car.pace = 1
		else
			local pace = self.botSkill + ((i * 7) % 5 - 2) * 0.006
			if lead then
				local gap = math.clamp((lead - car.state.dist) / Config.Bots.BalanceDistance, -1, 1)
				pace += gap > 0 and gap * Config.Bots.CatchUp or gap * Config.Bots.SlowDown
			end
			car.pace = math.round(pace * 200) / 200
		end
	end
end

function Match:order()
	local racers = {}
	for i, car in self.cars do
		racers[i] = car.racer
	end
	local order = RaceRules.order(racers)
	for place, racer in order do
		self.cars[racer.id].position = place
	end
	return order
end

function Match:updateRules()
	for _, car in self.cars do
		local best = car.racer.bestLap
		local event = RaceRules.update(car.racer, car.state.dist, self.raceTime, Track.Length)
		local mixed = car.mixedLap and (event == "lap" or event == "finish")
		if mixed then
			car.racer.bestLap, car.mixedLap = best, nil
		end
		if event == "lap" then
			self.emit({ type = "Lap", car = car.id, lap = car.racer.lap, time = car.racer.lastLap, mixed = mixed })
		elseif event == "finish" then
			if car.human and not self.firstHumanFinish then
				self.firstHumanFinish = self.raceTime
			end
			self:order()
			self.emit({ type = "Finish", car = car.id, time = car.racer.finishTime, position = car.position })
		end
	end
end

function Match:isOver()
	local humans, running = 0, 0
	for _, car in self.cars do
		if car.human then
			humans += 1
			if not car.racer.finishTime then
				running += 1
			end
		end
	end
	if humans == 0 then
		return true
	end
	if running == 0 then
		return self.raceTime > self.firstHumanFinish + 1.5
	end
	return self.raceTime > Config.Match.MaxRaceTime
		or (self.firstHumanFinish ~= nil and self.raceTime > self.firstHumanFinish + Config.Match.FinishGrace)
end

-- One fixed step.
function Match:step()
	if self.phase == "Done" then
		return
	end
	self.tick += 1
	self.time = self.tick * DT
	if self.phase == "Countdown" then
		for _, car in self.cars do
			if car.human and car.getInput then
				car.getInput() -- keep the queue moving, but nobody drives yet
			end
		end
		if self.time >= Config.Match.CountdownTime then
			self.phase = "Race"
			self.emit({ type = "Go", tick = self.tick })
		end
		return
	end
	self.raceTime += DT
	if self.tick % 15 == 0 then
		self:updatePace()
	end
	for _, car in self.cars do
		car.lat = select(2, Track.projectMain(car.state.x, car.state.z, car.state.index, 6))
		car.bot.lastLat = car.lat
	end
	for _, car in self.cars do
		if car.human and not car.racer.finishTime then
			car.input = car.getInput and car.getInput() or IDLE
			car.driven += DT
		else
			if car.human and car.getInput then
				car.getInput()
			end
			-- bot thinking is quantised by the network format only for players; bots stay on the server
			car.input = car.bot:think(car, self, DT)
		end
	end
	Stepper.step(self.cars, function(a, b, closing, nx, nz)
		self:onHit(a, b, closing, nx, nz)
	end)
	self:updateCounts()
	self:updateSaws()
	self:updateCrushers()
	self:updatePickups()
	self:updateRules()
	if self.tick % 6 == 0 then
		self:order()
	end
	if self:isOver() then
		self:order()
		self.phase = "Done"
	end
end

-- What a player did in this race so far, for the daily goals.
function Match:updateCounts()
	for _, car in self.cars do
		if car.human and not car.racer.finishTime then
			local c, count = car.state, car.count
			if c.drift ~= 0 then
				count.drift += DT
			end
			if c.boost > (car.lastBoost or 0) then
				count.boosts += 1
			end
			if c.short and self.time - (car.lastAlley or -math.huge) > 20 then -- once per visit
				count.alley += 1
				car.lastAlley = self.time
			end
			car.lastBoost = c.boost
		end
	end
end

function Match:tally(car, position, finished)
	local count, whole = car.count, finished and self:share(car) == 1
	return {
		races = finished and 1 or 0, wins = whole and position == 1 and 1 or 0, podium = whole and position <= 3 and 1 or 0,
		steals = car.steals, pickups = count.pickups, drift = count.drift, boosts = count.boosts, alley = count.alley,
	}
end

-- best lap of anyone so far
function Match:fastestLap()
	local fastest
	for _, car in self.cars do
		local lap = car.racer.bestLap
		if lap and (not fastest or lap < fastest) then
			fastest = lap
		end
	end
	return fastest
end

-- Final table, best first.
function Match:results()
	local fastest = self:fastestLap()
	local list = {}
	for place, racer in self:order() do
		local car = self.cars[racer.id]
		list[place] = {
			id = car.id,
			key = car.key,
			name = car.name,
			human = car.human,
			position = place,
			finished = racer.finishTime ~= nil,
			time = racer.finishTime,
			bestLap = racer.bestLap,
			bestLapOfRace = racer.bestLap ~= nil and racer.bestLap == fastest,
			steals = car.steals,
		}
	end
	return list
end

return Match
