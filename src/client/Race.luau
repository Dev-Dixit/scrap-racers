-- One race on the player's machine: prediction, car models, camera, effects and news.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local CarSim = require(Shared.CarSim)
local PartCatalog = require(Shared.PartCatalog)
local Predict = require(Shared.Predict)
local Protocol = require(Shared.Protocol)
local Track = require(Shared.Track)
local Audio = require(script.Parent.Audio)
local CarModel = require(script.Parent.CarModel)
local Controls = require(script.Parent.Controls)
local Hud = require(script.Parent.Hud)
local Pickups = require(script.Parent.Pickups)
local Scenery = require(script.Parent.Scenery)
local Tutorial = require(script.Parent.Tutorial)
local UI = require(script.Parent.Widgets)

local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local CAM = Config.Camera
local STEP = CarSim.DT

local Race = {}
Race.__index = Race

-- picture: only when the race is already running, see Match:picture. picture.watch is the car to look at.
-- teach: show the tutorial once the player drives
function Race.new(parent, roster, myKey, sendInput, picture, teach)
	local self = setmetatable({
		roster = roster, models = {}, looks = {}, sendInput = sendInput, behind = 0, camYaw = nil, shake = 0, fov = CAM.Fov,
		count = nil, finished = false, wrongWay = 0, myKey = myKey, info = {}, tutorial = teach and Tutorial.new() or nil,
	}, Race)
	self.folder = Instance.new("Folder")
	self.folder.Name = "Race"
	for _, car in roster do
		if car.key ~= nil and car.key == myKey then
			self.me = car.id
		end
	end
	for _, car in roster do
		self.info[car.id] = picture and picture.cars[car.id] or { lap = 1, steals = 0 }
		self:build(car)
	end
	self.view = self.me or picture.watch -- the car on the screen
	self.folder.Parent = parent
	self.predict = Predict.new(self.me)
	Pickups.start(self.folder)
	if picture then
		for _, id in picture.gone do
			Pickups.taken(id)
		end
		for _, drop in picture.drops do
			Pickups.drop(drop)
		end
	end
	Hud.show(true, roster, self.view)
	self:watch(self.view)
	Controls.show(self.me ~= nil)
	return self
end

function Race:build(car)
	if self.models[car.id] then
		self.models[car.id]:destroy()
	end
	local model = CarModel.new(self.folder, car)
	model:addEffects(car)
	model:setLoadout(0)
	if car.id ~= self.me then
		model:nameTag((car.level and `[{car.level}] ` or "") .. car.name, car.gold and UI.Gold or car.human and UI.Good or UI.Text)
	end
	self.models[car.id] = model
end

-- shows another car; its driver is named while the player is only watching
function Race:watch(id)
	self.view, self.camYaw, self.camY, self.lastMode, self.flying = id, nil, nil, nil, 0
	Hud.watching(not self.me and self.roster[id].name or nil)
end

-- the next car (1) or the previous one (-1)
function Race:nextCar(by)
	if not self.me and not self.taking then
		self:watch((self.view - 1 + by) % #self.roster + 1)
		return self.view
	end
	return nil
end

-- somebody new drives a car: a late joiner, or a bot in place of a leaver
function Race:newDriver(e)
	local car, info = self.roster[e.car], self.info[e.car]
	car.name, car.human, car.key = e.name, e.human, e.key
	car.level, car.gold = nil, nil -- a bot has none
	for key, value in e.look or {} do
		car[key] = value
	end
	if e.human then
		info.steals, info.best = e.steals, e.best
	end
	if e.human and e.key == self.myKey then
		self.me, self.predict.myId, self.taking = e.car, e.car, false
		self:watch(e.car)
		Controls.show(true)
		Hud.shout("DRIVE!", UI.Good, 0.6)
		Audio.play("CountdownGo")
	end
	self:build(car)
	Hud.mark(car, e.car == self.view)
end

function Race:name(id)
	return id == self.me and "You" or self.roster[id].name
end

function Race:snapshot(packet)
	local snap = Protocol.decodeSnapshot(packet)
	if snap then
		self.predict:apply(snap)
	end
end

function Race:near(id, range)
	local a, b = self.predict.byId[id], self.predict.byId[self.view]
	return a and b and (a.state.x - b.state.x) ^ 2 + (a.state.z - b.state.z) ^ 2 < range * range
end

function Race:event(e)
	local me = self.me
	local car = self.predict.byId[e.victim or e.car or 0]
	if e.type == "Go" then
		Hud.shout("GO!", UI.Good, 0.5)
		Audio.play("CountdownGo")
	elseif e.type == "Bump" then
		if e.a == self.view or e.b == self.view then
			local force = math.clamp(e.force / 70, 0, 1)
			if force > 0.18 then
				self.shake = math.max(self.shake, force)
				Audio.play("RamHit", 0.3 + force * 0.7, 1.5 - force * 0.6)
			end
		end
	elseif e.type == "Knock" then
		local part = PartCatalog.Parts[e.part].Name
		if car then
			local s = car.state
			Pickups.fling(e.part, V(s.x, s.y + 4, s.z), V(s.vx, 0, s.vz))
			self.models[e.victim].fx.burst:Emit(26)
		end
		if e.attacker and not self.info[e.attacker].finishTime then
			self.info[e.attacker].steals += 1
		end
		if e.attacker == me and me then
			if self.tutorial then
				self.tutorial:knock()
			end
			Hud.news(`KNOCKED OFF A {part:upper()}!`, UI.Good)
		elseif e.victim == me then
			self.shake = 1
			Hud.news(`LOST YOUR {part:upper()}!`, UI.Bad)
		end
		if e.attacker then
			local verb = e.cause == "saw" and "sawed off" or "knocked off"
			local whose = e.victim == me and "your" or self.roster[e.victim].name .. "'s"
			local color = e.attacker == me and UI.Good or e.victim == me and UI.Bad or UI.Muted
			Hud.feed(`{self:name(e.attacker)} {verb} {whose} {part}`, color)
		end
	elseif e.type == "Flip" then
		Hud.feed(self:name(e.victim) .. " got flipped", e.victim == me and UI.Bad or UI.Muted)
	elseif e.type == "Crush" then
		Hud.feed(self:name(e.victim) .. " got flattened", e.victim == me and UI.Bad or UI.Gold)
		if e.victim == me then
			self.shake = 1.4
			Hud.shout("SQUASHED", UI.Bad)
		end
	elseif e.type == "Drop" then
		Pickups.drop(e)
	elseif e.type == "Pickup" then
		Pickups.taken(e.id)
		if e.car == me then
			Audio.play("PickupPart")
			if e.part then
				Hud.news(PartCatalog.Parts[e.part].Name:upper() .. ": " .. PartCatalog.Parts[e.part].Hint, UI.Gold)
			else
				Hud.news("FULLY LOADED: +NITRO", UI.Good)
			end
		end
	elseif e.type == "PickupGone" then
		Pickups.taken(e.id)
	elseif e.type == "PickupBack" then
		Pickups.back(e.id)
	elseif e.type == "Horn" then
		local a, b = self.predict.byId[e.car], self.predict.byId[self.view]
		if a and b then
			local far = math.sqrt((a.state.x - b.state.x) ^ 2 + (a.state.z - b.state.z) ^ 2)
			if far < Config.Horn.Hearing then
				Audio.play("Horn" .. e.horn, 1 - far / Config.Horn.Hearing)
			end
		end
	elseif e.type == "Ready" then
		self.taking = true
		self:watch(e.car)
		Hud.watching(nil)
		Hud.news(`GET READY: {self.roster[e.car].name}'s car is yours in {e.delay}`, UI.Gold)
	elseif e.type == "Roster" then
		self:newDriver(e)
	elseif e.type == "Lap" then
		local info = self.info[e.car]
		info.lap = e.lap
		local record = not e.mixed and (not info.best or e.time < info.best)
		info.best = record and e.time or info.best
		if e.car ~= me then
			return
		end
		Audio.play("LapDing")
		Hud.shout(e.lap == Config.Match.Laps and "FINAL LAP" or `LAP {e.lap}`, UI.Gold)
		Hud.news(UI.time(e.time) .. (record and e.lap > 2 and "  BEST LAP" or ""), UI.Text)
	elseif e.type == "Finish" then
		self.info[e.car].finishTime, self.info[e.car].place = e.time, e.position
		Hud.feed(`{self:name(e.car)} finished {UI.place(e.position)}`, e.car == me and UI.Gold or UI.Text)
		self.models[e.car]:celebrate(self.roster[e.car].finish)
		if e.car == me then
			self.finished = true
			if self.tutorial then
				self.tutorial:stop()
			end
			self.predict.autopilot = true
			Controls.show(false)
			Audio.play("FinishFanfare")
			Hud.shout(`{UI.place(e.position):upper()}!`, e.position == 1 and UI.Gold or UI.Text, 2)
		end
	end
end

local function flat(c)
	return c.vx * c.vx + c.vz * c.vz
end

-- frame of a car on the road, tilted to the ground or to its flight
function Race:frame(car, alpha, dt)
	local x, y, z, yaw = Predict.view(car, alpha)
	local s = car.state
	local pitch = 0
	if s.grounded and not s.short then
		local fx, fz = -math.sin(yaw), -math.cos(yaw)
		local i, t = Track.sampleAt(s.dist)
		local p, q = Track.Main[i], Track.Main[i % Track.Count + 1]
		local along = fx * p.tx + fz * p.tz
		pitch = math.atan((q.y - p.y) / p.len) * along * (t >= 0 and 1 or 0)
	elseif not s.grounded then
		pitch = math.atan2(s.vy, math.max(math.sqrt(flat(s)), 30)) * 0.8
	end
	local k = math.min(1, 10 * dt)
	car.pitch = (car.pitch or 0) + (pitch - (car.pitch or 0)) * k
	local lean = math.clamp(s.yawRate * 0.055, -0.13, 0.13) * (s.grounded and 1 or 0)
	car.lean = (car.lean or 0) + (lean - (car.lean or 0)) * k
	local roll, lift, squash = car.lean, 0, false
	if s.mode == CarSim.Flipped then
		local t = math.clamp((Config.Reset.FlipTime - s.modeTime) / 0.45, 0, 1)
		roll = math.pi * t
		lift = math.sin(t * math.pi) * 5 + t * 5.6
	elseif s.mode == CarSim.Crushed then
		squash = true
		lift = -2.2
	end
	return CF(x, y + lift, z) * A(0, yaw, 0) * A(car.pitch, 0, 0) * A(0, 0, roll), yaw, squash
end

function Race:update(dt, camera)
	local predict = self.predict
	-- simulate
	local input = Controls.read(dt)
	self.behind = math.min(self.behind + dt, STEP * 8)
	while self.behind >= STEP do
		self.behind -= STEP
		if not self.me then
			predict:coast()
			continue
		end
		local seq, inputs = predict:advance(self.finished and Predict.Idle or input)
		if seq then
			self.sendInput(Protocol.encodeInputs(seq, inputs))
			Controls.consumed()
			input.reset = false
		end
	end
	predict:settle(dt)
	local mine, info = predict.byId[self.view], self.info[self.view]
	if not mine then
		return
	end
	local alpha = self.behind / STEP
	local time = (predict.tick + alpha) * STEP
	local raceTime = time - Config.Match.CountdownTime

	-- countdown
	local count = math.ceil(-raceTime)
	if count ~= self.count and count >= 1 and count <= 3 then
		Hud.shout(tostring(count), UI.Gold, 0.35)
		Audio.play("CountdownBeep")
	end
	self.count = count
	local teaching = self.tutorial and not self.tutorial.over and self.me
	Hud.hint(raceTime < 3 and self.me ~= nil and not teaching)
	if teaching and raceTime > 1 then
		self.tutorial:update(mine.state, dt)
	end

	-- cars
	local frame, yaw = CF(), 0
	local ahead, saw = 1, 0
	for _, car in predict.cars do
		local s, model = car.state, self.models[car.id]
		local f, y = self:frame(car, alpha, dt)
		if car.id == self.view then
			frame, yaw = f, y
		elseif s.dist > mine.state.dist then
			ahead += 1
		end
		if PartCatalog.stats(car.loadout).Saw and s.mode == 0 then
			local far = math.sqrt((s.x - mine.state.x) ^ 2 + (s.z - mine.state.z) ^ 2)
			saw = math.max(saw, 1 - far / Config.SawHearing)
		end
		local speed = CarSim.speed(s)
		model:setLoadout(car.loadout)
		model:pose(f, speed, car.input.steer, dt)
		local fast = flat(s) > 900
		local rolling = s.grounded and s.mode == 0
		model:setEffect("dust", rolling and (fast and s.sand or s.drift ~= 0 or fast and self.roster[car.id].trail ~= "None"))
		model:setEffect("sparks", rolling and s.drift ~= 0 and s.charge >= Config.Drift.ChargeTime)
		model:setEffect("flame", s.mode == 0 and (s.burning or s.boost > 0))
		-- untouchable cars flicker
		local hide = s.ghost > 0 and math.floor(time * 14) % 2 == 0
		if hide ~= model.hidden then
			model.hidden = hide
			for _, part in model.model:GetDescendants() do
				if part:IsA("BasePart") and part ~= model.root then
					part.LocalTransparencyModifier = hide and 0.6 or 0
				end
			end
		end
		Hud.dot(car.id, s.x, s.z)
	end

	-- camera: follows the nose, but looks a little where the car is really going
	local s = mine.state
	local speed = math.sqrt(flat(s))
	local goal = yaw
	if s.mode ~= 0 then
		goal = self.camYaw or yaw
	elseif speed > 25 and CarSim.speed(s) > 0 then
		local travel = math.atan2(-s.vx, -s.vz)
		goal = yaw + math.clamp((travel - yaw + math.pi) % (2 * math.pi) - math.pi, -0.6, 0.6) * 0.45
	end
	self.camYaw = self.camYaw or yaw
	self.camYaw += ((goal - self.camYaw + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-CAM.Follow * dt))
	local at = frame.Position
	self.camY = (self.camY or at.Y) + (at.Y - (self.camY or at.Y)) * (1 - math.exp(-9 * dt))
	local spin = info.finishTime and math.clamp((raceTime - info.finishTime) * 0.35, 0, 2.4) or 0
	local back = A(0, self.camYaw + spin, 0)
	local base = V(at.X, self.camY, at.Z)
	local eye = base + back * V(0, CAM.Height, CAM.Distance)
	local look = base + back * V(0, CAM.LookHeight, -CAM.LookAhead * (info.finishTime and 0 or 1))
	self.shake *= math.exp(-5 * dt)
	local shake = self.shake * CAM.Shake + (s.burning and 0.05 or 0)
	local wobble = V(math.noise(time * 23, 1), math.noise(time * 23, 2), 0) * shake * 2.4
	camera.CFrame = CFrame.lookAt(eye + wobble, look + wobble * 0.4)
	local fov = CAM.Fov + math.clamp(speed / Config.Car.TopSpeed, 0, 1.2) * CAM.FovSpeed + (s.burning and CAM.FovNitro or 0)
	self.fov += (fov - self.fov) * math.min(1, 5 * dt)
	camera.FieldOfView = self.fov

	-- sounds that follow the car
	local rush = math.clamp(speed / 130, 0, 1)
	Audio.music("RaceMusic")
	Audio.loop("CanyonAmbience", 1)
	Audio.loop("Wind", rush * rush, 0.8 + rush * 0.5)
	Audio.loop("EngineLoop", 0.55 + rush * 0.45, 0.6 + rush * 1.3)
	Audio.loop("NitroLoop", s.burning and 1 or 0)
	Audio.loop("DriftLoop", s.drift ~= 0 and 1 or 0)
	Audio.loop("SawLoop", saw)
	if s.grounded and self.flying and self.flying > 0.35 then
		Audio.play("Land")
		self.shake = math.max(self.shake, 0.6)
	end
	self.flying = s.grounded and 0 or (self.flying or 0) + dt
	if s.mode == 0 and self.lastMode ~= 0 and self.lastMode then
		Audio.play("Respawn")
	end
	self.lastMode = s.mode

	Scenery.update(time, dt, camera, s.dist, function(where)
		local d = (where - at).Magnitude
		if d < 220 then
			Audio.play("CrusherSlam", 1 - d / 240, 0.7)
			self.shake = math.max(self.shake, 0.8 * (1 - d / 220))
		end
	end)
	Pickups.update(dt, eye)

	-- wrong way
	local here = Track.Main[(Track.sampleAt(s.dist))]
	local tx, tz = here.tx, here.tz
	local facing = -math.sin(yaw) * tx - math.cos(yaw) * tz
	self.wrongWay = (facing < -0.5 and s.mode == 0 and speed > 10 and not s.short) and self.wrongWay + dt or 0
	if self.wrongWay > 1 and self.me then
		self.wrongWay = 0
		Hud.news("WRONG WAY", UI.Bad)
	end

	Hud.car(s, PartCatalog.stats(mine.loadout), CarSim.speed(s))
	Hud.loadout(mine.loadout)
	Hud.race({
		place = info.place or ahead, lap = info.lap, best = info.best, steals = info.steals,
		time = info.finishTime or math.max(0, raceTime),
	})
end

function Race:destroy()
	Hud.show(false)
	Controls.show(false)
	Pickups.clear()
	Audio.stopLoops()
	self.folder:Destroy()
end

return Race
