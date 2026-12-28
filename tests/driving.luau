-- Car physics rules that must hold for players and bots alike.
local H = require("./harness")
local g = H.fresh()
local Config, CarSim, Track = g.require(g.shared.Config), g.require(g.shared.CarSim), g.require(g.shared.Track)
local stats = g.require(g.shared.PartCatalog).stats(0)

-- Drives straight along the road from a standstill at `at`. `reset` lists the steps that press R.
local function drive(at, seconds, reset, setup)
	local c = CarSim.new(at, 0)
	if setup then
		setup(c)
	end
	local safe = 0
	local input = { throttle = 1, steer = 0, drift = false, nitro = false, reset = false }
	local marks = {}
	for step = 1, math.floor(seconds * 60) do
		input.reset = reset[step] == true
		local _, _, _, tx, tz = Track.point(c.dist + 30, 0)
		local want = math.atan2(-tx, -tz)
		input.steer = math.clamp(-((want - c.yaw + math.pi) % (2 * math.pi) - math.pi) * 3, -1, 1)
		CarSim.step(c, input, stats, 1)
		safe += c.ghost > 0 and 1 / 60 or 0
		if step % 30 == 0 then
			marks[step / 60] = c.dist - at
		end
	end
	return marks, safe, c
end

H.test("pressing reset is never faster than driving", function()
	local clean = drive(100, 8, {})
	for _, press in { 1, 5, 20, 60, 120, 240 } do
		local marks = drive(100, 8, { [press] = true })
		for t, d in clean do
			H.ok(marks[t] <= d + 0.01, string.format("R at step %d leads after %.1f s: %.0f against %.0f studs", press, t, marks[t], d))
		end
	end
	local spam = {}
	for i = 1, 480 do
		spam[i] = true
	end
	local marks = drive(100, 8, spam)
	H.ok(marks[8] < clean[8] * 0.85, "holding R must be slow")
end)

H.test("reset at the start gives no free protection", function()
	local _, safe = drive(-30, 3, { true })
	H.ok(safe <= 0.75, "protected for " .. safe)
end)

H.test("reset still rescues a car that is stuck against a wall", function()
	local turned = function(c)
		c.yaw += math.pi * 0.5 -- nose to the wall
		c.x, c.z = Track.point(800, -19)
		c.x, _, c.z = Track.point(800, -19)
		c.y = select(2, Track.point(800, -19))
	end
	local _, _, c = drive(800, 3, { [10] = true }, turned)
	local _, lat = Track.projectMain(c.x, c.z)
	H.ok(math.abs(lat) < 6, "back in the middle of the road")
	H.ok(CarSim.speed(c) > 40, "and moving")
	H.eq(c.mode, 0)
end)

H.test("falling in the river still costs only a moment", function()
	local _, _, c = drive(Track.GapFrom + 30, 3, {}, function(c)
		c.y = -15
		c.grounded = false
	end)
	H.ok(CarSim.speed(c) > 50, "rolling again")
	H.eq(c.mode, 0)
end)

H.test("reset in the air over the river does not skip it", function()
	local _, _, c = drive(Track.GapFrom - 5, 1.5, { [15] = true }, function(c)
		c.vz = 100
	end)
	H.ok(c.dist < Track.GapFrom, "back before the ramp")
end)

if H.finish() > 0 then
	error("tests failed", 0)
end
