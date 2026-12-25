-- Car against car. Pure maths, shared by server and client prediction.
-- The return value describes the hit; only the server acts on it.

local Config = require(script.Parent.Config)

local Collide = {}

local R, OFF = Config.Car.Radius, Config.Car.CircleOffset
local RAM = Config.Ram
local sin, cos, sqrt = math.sin, math.cos, math.sqrt

function Collide.solid(c)
	return c.ghost <= 0 and c.mode ~= 2 and c.mode ~= 3
end

-- Closest contact between the two circle pairs: normal from a to b, and distance.
local function contact(a, b)
	local afx, afz = -sin(a.yaw) * OFF, -cos(a.yaw) * OFF
	local bfx, bfz = -sin(b.yaw) * OFF, -cos(b.yaw) * OFF
	local best, bx, bz = math.huge, 0, 0
	for i = -1, 1, 2 do
		for j = -1, 1, 2 do
			local dx = (b.x + bfx * j) - (a.x + afx * i)
			local dz = (b.z + bfz * j) - (a.z + afz * i)
			local d = dx * dx + dz * dz
			if d < best then
				best, bx, bz = d, dx, dz
			end
		end
	end
	return sqrt(best), bx, bz
end
Collide.contact = contact

-- Pushes two cars apart and trades momentum.
-- Returns nil, or closing speed, normal x, normal z when they touched while closing in.
function Collide.pair(a, b, statsA, statsB)
	local dx, dz = b.x - a.x, b.z - a.z
	if dx * dx + dz * dz > (2 * (R + OFF)) ^ 2 or math.abs(a.y - b.y) > 6 then
		return nil
	end
	if not (Collide.solid(a) and Collide.solid(b)) then
		return nil
	end
	local dist, nx, nz = contact(a, b)
	if dist >= 2 * R then
		return nil
	end
	if dist < 0.01 then
		nx, nz, dist = 1, 0, 1
	end
	nx /= dist
	nz /= dist
	local overlap = (2 * R - dist) / 2
	a.x -= nx * overlap
	a.z -= nz * overlap
	b.x += nx * overlap
	b.z += nz * overlap

	local ca = a.vx * nx + a.vz * nz
	local cb = b.vx * nx + b.vz * nz
	local closing = ca - cb
	if closing <= 0 then
		return nil
	end
	local impulse = closing * (1 + RAM.Bounce) / 2
	local toA = impulse * statsA.Recoil
	local toB = impulse * statsB.Recoil
	if ca > -cb then -- a is the one driving into b
		toA *= RAM.AttackerKeeps
		toB *= statsA.Shove
	else
		toB *= RAM.AttackerKeeps
		toA *= statsB.Shove
	end
	a.vx -= nx * toA
	a.vz -= nz * toA
	b.vx += nx * toB
	b.vz += nz * toB
	-- a glancing hit also turns the car that was struck
	local sideB = nx * cos(b.yaw) - nz * sin(b.yaw)
	local sideA = -nx * cos(a.yaw) + nz * sin(a.yaw)
	local spin = RAM.ShoveSpin * math.min(closing / 60, 1)
	b.yawRate -= sideB * spin
	a.yawRate -= sideA * spin
	return closing, nx, nz
end

-- Is `c` hitting along direction (nx, nz) with its nose, or with spiked wheels?
function Collide.canRam(c, stats, nx, nz)
	local front = -sin(c.yaw) * nx - cos(c.yaw) * nz
	if front > RAM.FrontCone then
		return true
	end
	return stats.SideRam and math.abs(cos(c.yaw) * nx - sin(c.yaw) * nz) > RAM.FrontCone
end

return Collide
