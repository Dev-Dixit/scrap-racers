-- Saves under stress: crashes, two servers, slow requests, shutdowns, and pay at the finish.
local H = require("./harness")
local Fake = require("./fakeRoblox")
local CarSimNode, TrackNode = Fake.tree.shared.CarSim, Fake.tree.shared.Track
local run = Fake.run

-- a save as version 1 of the game wrote it
local function oldSave(scrap, lock)
	return {
		version = 1, scrap = scrap, paints = { Rust = true, Teal = true }, trails = { None = true }, parts = { V8 = true },
		paint = "Teal", trail = "None", part = "V8", races = 9, wins = 3, steals = 21, bestLap = 51.5, lock = lock,
	}
end
local function epoch()
	return 1700000000 + math.floor(Fake.now)
end
local function hello(p)
	Fake.act(p, "Hello")
end
-- puts a player's car just before the flag on the last lap
local function nearFlag(server, id)
	local CarSim, Track = server.require(CarSimNode), server.require(TrackNode)
	for _, car in server.match.cars do
		if car.key == id then
			local d = 3 * Track.Length - 40
			car.state = CarSim.new(d, 0)
			local s = car.state
			s.vx, s.vz = -math.sin(s.yaw) * 80, -math.cos(s.yaw) * 80
			car.racer.dist, car.racer.passed = d, 36
			return car
		end
	end
	error("no such car")
end

H.test("after a crash the save is waited for, never replaced by a blank one", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(777, { id = "crashed-server", at = epoch() })
	local server = Fake.server({ cloud = cloud, jobId = "b" })
	local p, log = Fake.join(server, 1, "Ann")
	run(1)
	hello(p)
	run(40)
	H.ok(not log.Profile, "nothing is shown as the player's progress while the save is locked")
	H.ok(log.Saving and log.Saving[1] == "loading", "the player is told the save is loading")
	H.eq(cloud.data.u1.scrap, 777)
	run(400)
	H.ok(log.Profile, "the save arrives once the lock runs out")
	H.eq(log.Profile[1].scrap, 777)
	H.eq(log.Profile[1].part, "V8")
	Fake.act(p, "Buy", "Paint", "Crimson")
	Fake.leave(p)
	run(5)
	H.eq(cloud.data.u1.scrap, 677)
	H.eq(cloud.data.u1.lock, nil)
	server.dead = true
end)

H.test("a save service outage is waited out too", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(500)
	cloud.fail = function()
		return "502: API Services rejected request"
	end
	local server = Fake.server({ cloud = cloud, jobId = "b" })
	local p, log = Fake.join(server, 1, "Ann")
	run(1)
	hello(p)
	run(60)
	H.ok(not log.Profile, "no blank profile")
	cloud.fail = nil
	run(20)
	H.eq(log.Profile[1].scrap, 500)
	server.dead = true
end)

H.test("racing while the save loads: the pay is added once it arrives", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(777, { id = "crashed-server", at = epoch() })
	local server = Fake.server({ cloud = cloud, jobId = "b" })
	local p, log = Fake.join(server, 1, "Ann")
	run(1)
	hello(p)
	Fake.act(p, "Ready", true)
	run(8)
	H.ok(log.Race, "the race starts without the save")
	nearFlag(server, 1)
	run(5)
	H.ok(log.Reward, "paid at the finish")
	H.ok(not log.Profile)
	run(420)
	H.eq(log.Profile[1].scrap, 777 + log.Reward[1].total)
	H.eq(log.Profile[1].races, 10)
	server.dead = true
end)

H.test("a server that lost a save to another server never writes it again", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(100)
	local a = Fake.server({ cloud = cloud, jobId = "a" })
	local pa = Fake.join(a, 1, "Ann")
	run(1)
	hello(pa)
	-- server a cannot reach the save service for a long time; the player shows up on server b
	cloud.fail = function()
		return "503"
	end
	run(500)
	cloud.fail = nil
	a.dead = true -- frozen: its clock events stop while b works
	local b = Fake.server({ cloud = cloud, jobId = "b" })
	cloud.data.u1.lock.at = epoch() - 5000
	local pb, logb = Fake.join(b, 1, "Ann")
	run(2)
	hello(pb)
	run(1)
	H.ok(logb.Profile, "b has the save")
	Fake.act(pb, "Buy", "Paint", "Crimson") -- exactly 100 scrap
	run(1)
	Fake.leave(pb)
	run(3)
	local after = cloud.data.u1.scrap
	H.eq(cloud.data.u1.lock, nil, "b let go")
	-- a wakes up and tries to save what it remembers
	a.dead = false
	Fake.act(pa, "Buy", "Trail", "Ember")
	run(130)
	Fake.leave(pa)
	run(10)
	H.eq(cloud.data.u1.scrap, after, "a must not overwrite b's save")
	H.eq(cloud.data.u1.paints.Crimson, true)
	a.dead, b.dead = true, true
end)

H.test("leaving and coming straight back never loses the last save", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(300)
	local server = Fake.server({ cloud = cloud, jobId = "a" })
	local p = Fake.join(server, 1, "Ann")
	run(1)
	hello(p)
	Fake.act(p, "Buy", "Paint", "Crimson")
	cloud.delay = 4
	Fake.leave(p)
	run(0.5)
	cloud.delay = 0 -- the new visit's requests overtake the old save
	local p2, log2 = Fake.join(server, 1, "Ann")
	run(0.5)
	hello(p2)
	run(20)
	H.eq(log2.Profile[1].scrap, 200)
	H.eq(log2.Profile[1].paints.Crimson, true)
	Fake.leave(p2)
	run(5)
	H.eq(cloud.data.u1.scrap, 200)
	server.dead = true
end)

H.test("shutdown waits for saves that leaving players already started", function()
	local cloud = Fake.cloud()
	cloud.data.u1, cloud.data.u2 = oldSave(300), oldSave(400)
	local server = Fake.server({ cloud = cloud, jobId = "a" })
	local p1, p2 = Fake.join(server, 1, "Ann"), Fake.join(server, 2, "Bo")
	run(1)
	hello(p1)
	hello(p2)
	Fake.act(p1, "Buy", "Paint", "Crimson")
	Fake.act(p2, "Buy", "Paint", "Crimson")
	cloud.delay = 6
	Fake.leave(p1) -- PlayerRemoving comes first, BindToClose after
	Fake.leave(p2)
	local took = Fake.shutdown(server)
	H.eq(cloud.data.u1.scrap, 200, "Ann's save landed before the server was gone")
	H.eq(cloud.data.u2.scrap, 300, "Bo's too")
	H.ok(took < 28, "in good time")
end)

H.test("shutdown is not held up by a save that is still loading", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(777, { id = "crashed-server", at = epoch() })
	local server = Fake.server({ cloud = cloud, jobId = "a" })
	hello((Fake.join(server, 1, "Ann")))
	run(5)
	H.ok(Fake.shutdown(server) < 28)
	H.eq(cloud.data.u1.scrap, 777)
	H.eq(cloud.data.u1.lock.id, "crashed-server")
end)

H.test("finishing pays and saves at the flag, exactly once, even if the player then leaves", function()
	local cloud = Fake.cloud()
	cloud.data.u1, cloud.data.u2 = oldSave(100), oldSave(100)
	local server = Fake.server({ cloud = cloud, jobId = "a" })
	local p1, log1 = Fake.join(server, 1, "Ann")
	local p2, log2 = Fake.join(server, 2, "Bo")
	run(1)
	hello(p1)
	hello(p2)
	Fake.act(p1, "Ready", true)
	Fake.act(p2, "Ready", true)
	run(8)
	nearFlag(server, 1)
	run(3)
	H.eq(log1.count.Reward, 1, "paid at the flag")
	H.ok(server.match, "the race goes on for Bo")
	local total = log1.Reward[1].total
	H.ok(total >= 120, "first place pays")
	run(1)
	H.eq(cloud.data.u1.scrap, 100 + total, "saved at the flag")
	H.eq(cloud.data.u1.races, 10)
	Fake.leave(p1)
	run(60)
	H.eq(cloud.data.u1.scrap, 100 + total)
	H.eq(cloud.data.u1.races, 10)
	H.eq(cloud.data.u1.wins, 4)
	H.eq(log2.count.Reward, 1, "Bo ran out of time and is paid for taking part")
	H.ok(log2.Reward[1].total < 80, "but not for a finish")
	server.dead = true
end)

H.test("staying to the end does not pay a second time", function()
	local cloud = Fake.cloud()
	cloud.data.u1 = oldSave(100)
	local server = Fake.server({ cloud = cloud, jobId = "a" })
	local p, log = Fake.join(server, 1, "Ann")
	run(1)
	hello(p)
	Fake.act(p, "Ready", true)
	run(8)
	nearFlag(server, 1)
	run(10)
	H.ok(log.Results, "the results came")
	H.eq(log.count.Reward, 1)
	Fake.leave(p)
	run(2)
	H.eq(cloud.data.u1.scrap, 100 + log.Reward[1].total)
	server.dead = true
end)

if H.finish() > 0 then
	error("tests failed", 0)
end
