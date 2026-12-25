-- One bot driver. Produces the same kind of input a player sends, so bots obey the same physics.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Track = require(Shared.Track)
local Crushers = require(Shared.Crushers)
local PartCatalog = require(Shared.PartCatalog)

local B = Config.Bots
local CAR = Config.Car
local LANE = Config.Track.HalfWidth - 9

local Bot = {}
Bot.__index = Bot

function Bot.new(style, random)
	return setmetatable({
		style = style,
		random = random,
		laneBias = (random() - 0.5) * 16,
		goalLane = nil,
		target = nil,
		thinkIn = random() * 0.3,
		mistakeIn = 6 + random() * 10,
		mistake = nil,
		mistakeLeft = 0,
		useShortcut = false,
		decided = false,
		drifting = 0,
		nitroOn = false,
		reaction = 0.05 + random() * 0.3,
		input = { throttle = 0, steer = 0, drift = false, nitro = false, reset = false },
	}, Bot)
end

local function angleTo(c, x, z)
	local want = math.atan2(-(x - c.x), -(z - c.z))
	return (want - c.yaw + math.pi) % (2 * math.pi) - math.pi
end

-- Slow decisions, a few times per second: what to chase and which lane to use.
function Bot:decide(me, world)
	local c, style, random = me.state, self.style, self.random
	self.goalLane, self.target = nil, nil
	local s = c.dist % Track.Length

	-- scrap ahead
	if random() < 0.35 + style.Scrap * 0.6 then
		local best = 230
		for _, pickup in world.pickups do
			if pickup.active and not pickup.short then
				local ahead = Track.wrapDelta(pickup.s - s)
				if ahead > 18 and ahead < best then
					local side = math.abs(pickup.lat - (self.lastLat or 0))
					if side < ahead * 0.35 then
						best = ahead
						self.goalLane = pickup.lat
					end
				end
			end
		end
	end
	-- rivals worth hitting
	if style.Aggression > 0.1 and random() < style.Aggression then
		local best = B.RamDistance
		for _, other in world.cars do
			local o = other.state
			if other ~= me and o.safe <= 0 and o.ghost <= 0 and o.mode == 0 and other.loadout ~= 0 and math.abs((other.lat or 0) - (self.lastLat or 0)) < 16 then
				local gap = o.dist - c.dist
				if gap > 5 and gap < best then
					best = gap
					self.target = other
				end
			end
		end
	end
	-- shortcut choice, made once on each approach
	local toFork = Track.ShortFrom - s
	if toFork > 0 and toFork < 260 then
		if not self.decided then
			self.decided = true
			self.useShortcut = random() < style.Risk
		end
	elseif toFork > 300 or s > Track.ShortTo then
		self.decided, self.useShortcut = false, false
	end
	self.laneBias = math.clamp(self.laneBias + (random() - 0.5) * 7, -LANE, LANE)
	-- save nitro for straights
	local bend = math.abs(Track.curvature(s, 150))
	self.nitroOn = c.nitro > (30 - style.Nitro * 18) and bend < 0.0035 and random() < 0.25 + style.Nitro * 0.7
end

-- Should the bot wait for the next crusher? Returns true to brake.
function Bot:crusherAhead(c, speed, time)
	local ss = Track.projectShort(c.x, c.z)
	local reach = Config.Crushers.HalfLength + 8
	for i, at in Track.Crushers do
		local before = at - reach - ss
		if before > 0 and before < 95 then
			local v = math.max(speed, 45)
			local enter, leave = before / v, (before + reach * 2) / v
			local margin = 0.22 - self.style.Risk * 0.14
			local clear = true
			for k = 0, 6 do
				local t = time + enter - margin + (leave - enter + margin * 2) * k / 6
				if Crushers.gap(i, t) < Config.Crushers.SafeHeight + 3 then
					clear = false
				end
			end
			return not clear and before < 14 + speed * speed / 210
		end
	end
	return false
end

function Bot:think(me, world, dt)
	local c, input = me.state, self.input
	local stats = PartCatalog.stats(me.loadout)
	local speed = math.sqrt(c.vx * c.vx + c.vz * c.vz)
	self.thinkIn -= dt
	if self.thinkIn <= 0 then
		self.thinkIn = 0.22 + self.random() * 0.2
		self:decide(me, world)
	end

	local s = c.dist % Track.Length
	local look = B.LookaheadBase + speed * B.LookaheadPerSpeed
	local bend = Track.curvature(c.dist + look * 0.4, 70)
	local tx, tz, waiting
	local onShort = self.useShortcut and s > Track.ShortFrom - 25 and s < Track.ShortTo - 20
	if c.short or onShort then
		local ss = Track.projectShort(c.x, c.z)
		tx, _, tz = Track.shortPoint(ss + math.min(look, 48), math.clamp(self.laneBias * 0.3, -5, 5))
		waiting = self:crusherAhead(c, speed, world.time)
	else
		-- hug the inside of bends, use the personal lane on straights
		local lane = self.laneBias + math.clamp(bend * 2600, -13, 13)
		if self.goalLane then
			lane = self.goalLane
		end
		for _, other in world.cars do
			if other ~= me and other ~= self.target then
				local gap = other.state.dist - c.dist
				if gap > 4 and gap < B.AvoidDistance and other.lat and math.abs(other.lat - lane) < 9 then
					lane += other.lat > lane and -9 or 9
				end
			end
		end
		lane = math.clamp(lane, -LANE, LANE)
		tx, _, tz = Track.point(c.dist + look, lane)
	end
	local target = self.target
	if target and target.state.mode == 0 and target.state.dist - c.dist < B.RamDistance and not c.short then
		local o = target.state
		local lead = 0.15
		tx, tz = o.x + o.vx * lead, o.z + o.vz * lead
	end

	local angle = angleTo(c, tx, tz)
	local steer = math.clamp(-angle * 3.1, -1, 1)
	local throttle = 1

	-- corner speed: how fast can we turn this much?
	local worst = math.abs(bend)
	for ahead = 60, 150, 45 do
		worst = math.max(worst, math.abs(Track.curvature(c.dist + ahead, 60)))
	end
	local limit = math.sqrt(B.CornerGrip * (1.25 - self.style.Care * 0.25) / math.max(worst, 0.001)) * (stats.TurnRate / CAR.TurnRate)
	if speed > limit and not c.short then
		throttle = speed > limit * 1.12 and -0.5 or 0.2
	end

	-- drifting through real corners
	local wantsDrift = math.abs(bend) > 0.0048 - self.style.Drift * 0.0016 and speed > 62 and not c.short and not waiting
	if c.drift == 0 then
		input.drift = wantsDrift and math.abs(steer) > 0.35 and (steer > 0) == (bend > 0)
	else
		input.drift = wantsDrift and math.abs(angle) > 0.02 or math.abs(angle) > 0.16
		if c.drift * -angle < -0.12 then
			input.drift = false
		end
	end

	if waiting then
		throttle = speed > 10 and -1 or 0
	end
	-- the river needs speed: never lift on the ramp
	if s > Track.GapFrom - 190 and s < Track.GapTo then
		throttle = 1
		input.drift = false
	end

	-- small human mistakes
	self.mistakeIn -= dt
	if self.mistakeIn <= 0 then
		local gap, len = B.MistakeGap, B.MistakeTime
		self.mistakeIn = gap[1] + self.random() * (gap[2] - gap[1]) * (1.6 - self.style.Mistakes)
		if self.random() < self.style.Mistakes then
			self.mistakeLeft = len[1] + self.random() * (len[2] - len[1])
			self.mistake = self.random() < 0.5 and "lift" or "wobble"
			self.wobble = self.random() < 0.5 and -0.7 or 0.7
		end
	end
	if self.mistakeLeft > 0 then
		self.mistakeLeft -= dt
		if self.mistake == "lift" then
			throttle = math.min(throttle, 0.15)
		else
			steer = math.clamp(steer + self.wobble, -1, 1)
		end
	end

	-- facing the wrong way: turn round
	if math.abs(angle) > 2 then
		steer = angle > 0 and -1 or 1
		throttle = 0.6
	end
	-- pinned against something slow: back off for a moment
	if speed < 6 and throttle > 0 and c.mode == 0 then
		self.pinned = (self.pinned or 0) + dt
		if self.pinned > 0.9 then
			steer = -steer
			throttle = -1
		end
	else
		self.pinned = 0
	end

	input.throttle, input.steer = throttle, steer
	if target and self.style.Aggression > 0.25 and c.nitro > 12 and math.abs(angle) < 0.2 then
		self.nitroOn = true
	end
	input.nitro = self.nitroOn and throttle > 0.9 and not waiting
	return input
end

return Bot
