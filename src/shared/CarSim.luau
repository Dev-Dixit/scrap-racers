-- Arcade car physics. One pure function advances one car by one fixed step.
-- The server runs it for every car; each player runs the same code to predict without lag.
-- Yaw follows Roblox: yaw 0 looks along -Z, positive yaw turns left.

local Config = require(script.Parent.Config)
local Track = require(script.Parent.Track)

local CarSim = {}

local CAR, DRIFT, NITRO, RESET, JUMP = Config.Car, Config.Drift, Config.Nitro, Config.Reset, Config.Jump
local SAND_FROM = Config.Track.SandFrom
local GAP_FROM, GAP_TO = Track.GapFrom, Track.GapTo
local PAD_FROM, PAD_TO = Track.PadFrom, Track.PadTo
local sin, cos, abs, sqrt, exp, clamp = math.sin, math.cos, math.abs, math.sqrt, math.exp, math.clamp

CarSim.Drive, CarSim.Flipped, CarSim.Fallen, CarSim.Crushed = 0, 1, 2, 3
CarSim.DT = 1 / Config.Net.StepsPerSecond

-- numeric fields, in network order
CarSim.Fields = {
	"x", "y", "z", "vx", "vy", "vz", "yaw", "yawRate", "nitro", "charge", "boost", "stuck", "modeTime",
	"safe", "ghost", "dist", "manual",
}

function CarSim.new(dist, lat)
	local x, y, z, tx, tz = Track.point(dist, lat)
	return {
		x = x, y = y, z = z, vx = 0, vy = 0, vz = 0,
		yaw = math.atan2(-tx, -tz), yawRate = 0,
		nitro = NITRO.StartAmount, charge = 0, boost = 0,
		stuck = 0, modeTime = 0, safe = 0, ghost = 0, dist = dist, manual = 0,
		mode = 0, drift = 0, grounded = true, burning = false, index = (Track.sampleAt(dist)),
		short = false, sand = false,
	}
end

function CarSim.copy(from, to)
	for k, v in from do
		to[k] = v
	end
	return to
end

function CarSim.speed(c)
	return -c.vx * sin(c.yaw) - c.vz * cos(c.yaw)
end

function CarSim.wreck(c, mode, time)
	if c.mode ~= 0 then
		return
	end
	c.mode, c.modeTime, c.drift, c.charge, c.burning = mode, time, 0, 0, false
end

-- Puts the car upright on the main road, rolling, and briefly untouchable.
-- After a reset the driver asked for it rolls slower, so the key can never win time.
function CarSim.respawn(c)
	local asked = c.manual > RESET.ManualCooldown - RESET.ManualTime - 0.05
	local speed = asked and RESET.ManualSpeed or RESET.RespawnSpeed
	local s = c.dist % Track.Length
	if s > GAP_FROM - 230 and s < GAP_TO + 12 then
		c.dist += GAP_FROM - 230 - s -- a run-up long enough to clear the river
	end
	local x, y, z, tx, tz = Track.point(c.dist, 0)
	c.x, c.y, c.z = x, y, z
	c.yaw, c.yawRate = math.atan2(-tx, -tz), 0
	c.vx, c.vy, c.vz = tx * speed, 0, tz * speed
	c.mode, c.modeTime, c.drift, c.charge, c.boost, c.stuck = 0, 0, 0, 0, 0, 0
	c.ghost, c.grounded, c.short = asked and RESET.ManualSafe or RESET.SafeTime, true, false
	c.index = (Track.sampleAt(c.dist))
end

-- input: throttle -1..1, steer -1..1 (right positive), drift, nitro, reset
-- pace: small speed multiplier used to balance bots (1 for players)
function CarSim.step(c, input, stats, pace)
	local dt = CarSim.DT
	c.safe = c.safe > dt and c.safe - dt or 0
	c.ghost = c.ghost > dt and c.ghost - dt or 0
	c.manual = c.manual > dt and c.manual - dt or 0
	local throttle, steer = input.throttle, input.steer

	if c.mode ~= 0 then
		c.modeTime -= dt
		if c.modeTime < 0.002 then -- not 0: numbers arrive rounded, and one side would finish a step late
			CarSim.respawn(c)
			return
		end
		throttle, steer = 0, 0
		local slow = exp(-(c.mode == 1 and 1.3 or 6) * dt)
		c.vx *= slow
		c.vz *= slow
		c.yaw += c.yawRate * dt
		c.yawRate *= exp(-1.5 * dt)
	elseif input.reset and c.manual <= 0 then
		c.manual = RESET.ManualCooldown
		CarSim.wreck(c, CarSim.Fallen, RESET.ManualTime)
		return
	end

	local sy, cy = sin(c.yaw), cos(c.yaw)
	local vf = -c.vx * sy - c.vz * cy
	local vr = c.vx * cy - c.vz * sy
	local top = stats.TopSpeed * pace
	local accel = stats.Accel
	local grip = stats.Grip

	-- nitro
	local burning = false
	if c.mode == 0 then
		if input.nitro and c.nitro > 0 and throttle > 0 and (c.burning or c.nitro > 6) then
			burning = true
			c.nitro = math.max(0, c.nitro - NITRO.Burn * dt)
			top *= stats.NitroSpeed
			accel += stats.NitroAccel
		else
			c.nitro = math.min(stats.NitroCapacity, c.nitro + stats.NitroRegen * dt)
		end
	end
	c.burning = burning
	if c.sand and c.grounded then
		top *= stats.SandSpeed
		grip *= stats.SandGrip
	end
	if c.boost > 0 then
		c.boost = math.max(0, c.boost - dt)
		top += DRIFT.BoostSpeed
		accel += 60
	end

	if c.grounded and c.mode == 0 then
		-- drift state
		if c.drift == 0 then
			if input.drift and abs(steer) > 0.2 and vf > DRIFT.MinSpeed then
				c.drift = steer > 0 and 1 or -1
				c.charge = 0
			end
		elseif not input.drift or vf < DRIFT.EndSpeed then
			if c.charge >= DRIFT.ChargeTime and vf >= DRIFT.EndSpeed then
				c.boost = 0.35 + math.min(c.charge - DRIFT.ChargeTime, 1.5) * 0.4
			end
			c.drift, c.charge = 0, 0
		else
			c.charge += dt
			c.nitro = math.min(stats.NitroCapacity, c.nitro + DRIFT.NitroPerSecond * dt)
		end

		-- engine and brakes
		if throttle > 0 then
			if vf < top then
				local ratio = math.max(vf, 0) / top
				vf = math.min(top, vf + accel * throttle * (1 - ratio * ratio * ratio) * dt + 2 * dt)
			else
				vf = math.max(top, vf - 34 * dt)
			end
		elseif throttle < 0 then
			if vf > 0 then
				vf = math.max(-1, vf + CAR.Brake * throttle * dt)
			else
				vf = math.max(-CAR.ReverseSpeed, vf + CAR.ReverseAccel * throttle * dt)
			end
		else
			vf -= clamp(vf, -CAR.Coast * dt, CAR.Coast * dt)
		end

		-- steering
		local speedShare = clamp(vf / stats.TopSpeed, -1, 1.3)
		local bite = clamp(vf / 24, -1, 1)
		local turn = steer * stats.TurnRate * bite * (1 - (1 - CAR.HighSpeedTurn) * clamp(abs(speedShare), 0, 1))
		if c.drift ~= 0 then
			turn = (steer * 0.72 + c.drift * DRIFT.BaseTurn) * stats.TurnRate * DRIFT.TurnBonus * 0.8
			grip *= DRIFT.Grip / CAR.Grip
		end
		c.yawRate += (-turn - c.yawRate) * math.min(1, CAR.TurnResponse * dt)
		c.yaw += c.yawRate * dt

		-- tyres: sideways slip fades and mostly becomes forward speed
		sy, cy = sin(c.yaw), cos(c.yaw)
		local ovx, ovz = c.vx, c.vz
		local slipBefore = ovx * cy - ovz * sy
		vr = slipBefore * exp(-grip * dt)
		local saved = slipBefore * slipBefore - vr * vr
		if saved > 0 and vf > 0 then
			vf = sqrt(vf * vf + saved * CAR.SlipToSpeed)
		end

		-- launch pads before the jump
		local s = c.dist % Track.Length
		if not c.short and s > PAD_FROM and s < PAD_TO and vf > JUMP.MinPadEntry and vf < JUMP.PadSpeed then
			vf = math.min(JUMP.PadSpeed, vf + JUMP.PadAccel * dt)
		end
		c.vx = -sy * vf + cy * vr
		c.vz = -cy * vf - sy * vr
	elseif c.mode == 0 then
		c.yawRate += (-steer * stats.TurnRate * CAR.AirTurn - c.yawRate) * math.min(1, 4 * dt)
		c.yaw += c.yawRate * dt
	end

	-- move
	local v2 = c.vx * c.vx + c.vz * c.vz
	if v2 > CAR.MaxSpeed * CAR.MaxSpeed then
		local k = CAR.MaxSpeed / sqrt(v2)
		c.vx *= k
		c.vz *= k
	end
	c.x += c.vx * dt
	c.z += c.vz * dt
	local short, s, lat, half, ground, tx, tz, index = Track.locate(c.x, c.z, c.index)
	local limit = half - CAR.HalfWidth
	if abs(lat) > limit then
		local side = lat > 0 and 1 or -1
		local nx, nz = -tz * side, tx * side -- points out of the road
		local push = abs(lat) - limit
		c.x -= nx * push
		c.z -= nz * push
		local out = c.vx * nx + c.vz * nz
		if out > 0 then
			c.vx -= nx * out * (1 + CAR.WallBounce)
			c.vz -= nz * out * (1 + CAR.WallBounce)
			local along = c.vx * tx + c.vz * tz
			local scrub = math.min(abs(along), out * 0.35 * stats.WallScrub)
			local sign = along > 0 and 1 or -1
			c.vx -= tx * scrub * sign
			c.vz -= tz * scrub * sign
			-- nudge the nose back along the road so nobody gets pinned
			local facing = -sin(c.yaw) * tx - cos(c.yaw) * tz
			if c.mode == 0 and facing > -0.2 then
				local want = math.atan2(-tx, -tz)
				local diff = (want - c.yaw + math.pi) % (2 * math.pi) - math.pi
				c.yaw += clamp(diff, -1, 1) * CAR.WallAlign * dt
			end
		end
	end
	c.dist += Track.wrapDelta(s - c.dist)
	c.short, c.index = short, index
	c.sand = abs(lat) > half * SAND_FROM

	-- height
	local overGap = not short and s >= GAP_FROM and s < GAP_TO
	if overGap then
		c.grounded = false
	end
	if c.grounded then
		c.vy = clamp((ground - c.y) / dt, -60, 60)
		c.y = ground
	else
		c.vy -= CAR.Gravity * dt
		c.y += c.vy * dt
		if not overGap and c.y <= ground then
			if ground - c.y > 7 then
				CarSim.wreck(c, CarSim.Fallen, RESET.FallTime) -- hit the river bank
			else
				c.y = ground
				c.grounded = true
				c.vy = 0
			end
		elseif c.mode ~= CarSim.Fallen and c.y < ground - RESET.FallDepth then
			CarSim.wreck(c, CarSim.Fallen, RESET.FallTime)
		end
		if c.y < Track.RiverBed then
			c.y, c.vy = Track.RiverBed, 0
		end
	end

	-- stuck: full throttle but going nowhere
	if c.mode == 0 then
		local moving = c.vx * c.vx + c.vz * c.vz > RESET.StuckSpeed ^ 2
		if abs(input.throttle) > 0.3 and not moving then
			c.stuck += dt
			if c.stuck > RESET.StuckTime then
				CarSim.respawn(c)
			end
		elseif moving then
			c.stuck = 0
		end
	end
end

return CarSim
