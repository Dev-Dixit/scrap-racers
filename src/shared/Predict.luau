-- Client-side prediction. Runs the same steps as the server, a little ahead of it, and folds every
-- snapshot back in: rewind to the server's truth, replay the inputs it has not seen yet, and blend
-- the difference away so nobody sees a jump. Pure logic, no Roblox services.

local Config = require(script.Parent.Config)
local Protocol = require(script.Parent.Protocol)
local Stepper = require(script.Parent.Stepper)
local Track = require(script.Parent.Track)

local Predict = {}
Predict.__index = Predict

local GO_TICK = math.ceil(Config.Match.CountdownTime * Config.Net.StepsPerSecond - 1e-6)
local MAX_PENDING = 60 -- a second without news from the server: stop guessing
local SNAP = 45 -- larger errors than this are not blended
Predict.GoTick = GO_TICK

local IDLE = { throttle = 0, steer = 0, drift = false, nitro = false, reset = false }

function Predict.new(myId)
	return setmetatable({
		myId = myId,
		cars = {}, -- array, same order as the server
		byId = {},
		tick = 0,
		lastTick = -1,
		seq = 0,
		pending = {}, -- { seq, input } not yet confirmed
		autopilot = false, -- after the finish the server drives our car
	}, Predict)
end

local function turn(a)
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function Predict:_step(input)
	self.tick += 1
	for _, car in self.cars do
		local s, p = car.state, car.prev
		p.x, p.y, p.z, p.yaw = s.x, s.y, s.z, s.yaw
		if car.id == self.myId and not self.autopilot then
			car.input = input
		end
	end
	if self.tick > GO_TICK then
		Stepper.step(self.cars)
	end
end

-- One fixed step with the player's newest input. Returns seq and the inputs to send, or nil when stalled.
function Predict:advance(input)
	if #self.cars == 0 or #self.pending >= MAX_PENDING then
		return nil
	end
	input = Protocol.quantise(input)
	self.seq += 1
	table.insert(self.pending, { seq = self.seq, input = input })
	self:_step(input)
	local send = {}
	for i = math.max(1, #self.pending - Config.Net.InputRedundancy + 1), #self.pending do
		table.insert(send, self.pending[i].input)
	end
	return self.seq, send
end

-- One fixed step for somebody who only watches: nothing to send, nothing to replay.
function Predict:coast()
	if #self.cars > 0 and self.tick - self.lastTick < MAX_PENDING then
		self:_step(IDLE)
	end
end

function Predict:apply(snapshot)
	if snapshot.tick <= self.lastTick then
		return false -- late or repeated packet
	end
	self.lastTick = snapshot.tick
	while self.pending[1] and self.pending[1].seq <= snapshot.ack do
		table.remove(self.pending, 1)
	end
	self.tick = snapshot.tick
	local shown = {}
	for i, new in snapshot.cars do
		local car = self.byId[new.id]
		new.state.index = (Track.sampleAt(new.state.dist))
		if not car then
			local s = new.state
			car = { id = new.id, prev = { x = s.x, y = s.y, z = s.z, yaw = s.yaw }, ex = 0, ey = 0, ez = 0, eyaw = 0 }
			self.byId[new.id] = car
		else
			local s, p = car.state, car.prev
			shown[car] = { s.x, s.y, s.z, s.yaw, p.x, p.y, p.z, p.yaw }
		end
		car.state, car.input, car.loadout, car.pace = new.state, new.input, new.loadout, new.pace
		self.cars[i] = car
	end
	for _, item in self.pending do
		self:_step(item.input)
	end
	for car, old in shown do
		local s, p = car.state, car.prev
		local dx, dy, dz, dyaw = old[1] - s.x, old[2] - s.y, old[3] - s.z, turn(old[4] - s.yaw)
		car.ex, car.ey, car.ez, car.eyaw = car.ex + dx, car.ey + dy, car.ez + dz, turn(car.eyaw + dyaw)
		if car.ex ^ 2 + car.ey ^ 2 + car.ez ^ 2 > SNAP * SNAP then
			car.ex, car.ey, car.ez, car.eyaw = 0, 0, 0, 0
			p.x, p.y, p.z, p.yaw = s.x, s.y, s.z, s.yaw
		else
			-- keep the motion between the last two steps continuous
			p.x, p.y, p.z, p.yaw = old[5] - dx, old[6] - dy, old[7] - dz, old[8] - dyaw
		end
	end
	return true
end

-- Fades prediction errors; call once per frame.
function Predict:settle(dt)
	local k = math.exp(-10 * dt)
	for _, car in self.cars do
		car.ex *= k
		car.ey *= k
		car.ez *= k
		car.eyaw *= k
	end
end

-- Where to draw a car, `alpha` of the way from the previous step to the current one.
function Predict.view(car, alpha)
	local s, p = car.state, car.prev
	return p.x + (s.x - p.x) * alpha + car.ex,
		p.y + (s.y - p.y) * alpha + car.ey,
		p.z + (s.z - p.z) * alpha + car.ez,
		p.yaw + turn(s.yaw - p.yaw) * alpha + car.eyaw
end

Predict.Idle = IDLE
return Predict
