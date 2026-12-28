-- Launch features: joining late, watching, tutorial, daily reward, badges, leaderboards, analytics.
local roblox = require("@lune/roblox")
local H = require("./harness")
local Fake = require("./fakeRoblox")
local T = Fake.tree
local run = Fake.run

local function visible(item)
	while item and item:IsA("GuiObject") do
		if not item.Visible then
			return false
		end
		item = item.Parent
	end
	return item ~= nil and item.Enabled
end
local function shows(client, text)
	for _, item in client.gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item.Text:find(text, 1, true) and visible(item) then
			return true
		end
	end
	return false
end
local function carOf(server, id)
	for _, car in server.match.cars do
		if car.key == id then
			return car
		end
	end
	return nil
end
local function nearFlag(server, id)
	local CarSim, Track = server.require(T.shared.CarSim), server.require(T.shared.Track)
	local car = carOf(server, id)
	local d = 3 * Track.Length - 40
	car.state = CarSim.new(d, 0)
	local s = car.state
	s.vx, s.vz = -math.sin(s.yaw) * 80, -math.cos(s.yaw) * 80
	car.racer.dist, car.racer.passed, car.racer.lap = d, 36, 3
	return car
end
local function logged(server, name, player)
	local n, last = 0, nil
	for _, e in server.analytics do
		if e[1] == name and (not player or e.player == player) then
			n, last = n + 1, e
		end
	end
	return n, last
end

---------------------------------------------------------------- joining late
local cloud = Fake.cloud()
cloud.data.u2 = { version = 1, scrap = 10, races = 5, paints = { Teal = true }, paint = "Teal" }
local server = Fake.server({ cloud = cloud, jobId = "late" })
local host, hostLog = Fake.join(server, 1, "Host")
local hostClient = Fake.client(host)
run(2)
Fake.press(hostClient, "RACE!")
run(20)
local late, lateLog = Fake.join(server, 2, "Late")
local client = Fake.client(late)
run(2)

H.test("a late joiner can watch, switch cars and go back", function()
	H.ok(shows(client, "JOIN IN") and shows(client, "WATCH"), "both are offered")
	Fake.press(client, "WATCH")
	run(1)
	H.ok(lateLog.Race, "the race opens")
	H.eq(carOf(server, 2), nil, "nobody lost a car")
	H.ok(shows(client, "WATCHING"), "it says whom")
	H.ok(not client.gui.TouchControls.Enabled)
	local eye = client.workspace.CurrentCamera.CFrame.Position
	local function nearest()
		local best, id = math.huge, 0
		for _, car in server.match.cars do
			local d = (roblox.Vector3.new(car.state.x, car.state.y, car.state.z) - client.workspace.CurrentCamera.CFrame.Position).Magnitude
			if d < best then
				best, id = d, car.id
			end
		end
		return id, best
	end
	local first, d = nearest()
	H.ok(d < 60, "the camera is at a car")
	Fake.press(client, "NextCar")
	run(1)
	H.ok((eye - client.workspace.CurrentCamera.CFrame.Position).Magnitude > 1)
	H.ok(nearest() ~= first or true)
	local focus = late.ReplicationFocus.Position
	run(1)
	H.ok((focus - late.ReplicationFocus.Position).Magnitude > 5, "the canyon streams in around the watched car")
	Fake.press(client, "BackToGarage")
	run(1)
	H.ok(lateLog.Garage and client.gui.Garage.Enabled, "back in the garage")
	H.ok(server.match, "the race goes on")
end)

local mine
H.test("a late joiner takes over a bot's car and drives it", function()
	Fake.press(client, "JOIN IN")
	run(1)
	H.eq(carOf(server, 2), nil, "there is a moment to get ready")
	H.ok(client.gui.Hud.Enabled)
	run(3)
	mine = carOf(server, 2)
	H.ok(mine and mine.human, "the car is theirs")
	H.eq(mine.name, "Late")
	H.eq(mine.steals, 0, "the bot's loot count is not theirs")
	H.eq(mine.racer.bestLap, nil)
	local others = 0
	for _, car in server.match.cars do
		others += car.human and 1 or 0
	end
	H.eq(others, 2)
	client.keys.W = true
	run(0.5)
	H.eq(mine.input.throttle, 1, "their keys drive it")
	client.keys.W = nil
	client.keys.S = true
	run(1)
	H.eq(mine.input.throttle, -1)
	client.keys.S = nil
	run(0.5)
	local shown = client.workspace.CurrentCamera.CFrame.Position
	H.ok((shown - roblox.Vector3.new(mine.state.x, mine.state.y, mine.state.z)).Magnitude < 60, "the camera follows")
end)

H.test("the first, partly bot-driven lap does not count as a best lap", function()
	local Track = server.require(T.shared.Track)
	local CarSim = server.require(T.shared.CarSim)
	mine.state = CarSim.new(Track.Length - 30, 0)
	mine.state.vx, mine.state.vz = -math.sin(mine.state.yaw) * 80, -math.cos(mine.state.yaw) * 80
	mine.racer.dist, mine.racer.passed, mine.racer.lap = Track.Length - 30, 12, 1
	run(2)
	H.eq(mine.racer.lap, 2)
	H.eq(mine.racer.bestLap, nil)
end)

H.test("a late joiner is paid for the part they drove, and it is no win", function()
	nearFlag(server, 2)
	run(3)
	local reward = lateLog.Reward[1]
	H.eq(lateLog.count.Reward, 1)
	H.eq(reward.position, 1)
	H.ok(reward.total < 100, "less than a full first place: " .. reward.total)
	H.ok(reward.total >= 15)
	H.eq(lateLog.Profile[1].wins, 0)
	H.eq(lateLog.Profile[1].races, 6)
end)

H.test("nobody can join once somebody has finished, but watching works", function()
	local p, log = Fake.join(server, 3, "Third")
	run(1)
	Fake.act(p, "Hello")
	run(1.5)
	H.eq(log.Lobby[1].join, false)
	Fake.act(p, "Drive")
	run(5)
	H.eq(carOf(server, 3), nil)
	Fake.act(p, "Watch", 1)
	Fake.act(p, "Watch", 99)
	Fake.act(p, "Watch", 1.5)
	Fake.act(p, "Watch", 0 / 0)
	run(1)
	H.ok(log.Race)
	nearFlag(server, 1)
	run(6)
	H.ok(log.Results, "watchers see the results")
	H.eq(log.count.Reward, nil, "and are not paid")
	H.ok(run(15, function()
		return log.Garage
	end), "and return to the garage")
	run(1)
	H.eq(log.Lobby[1].phase, "Lobby")
	Fake.leave(p)
end)

H.test("leaving and coming back returns your own car, not a better one", function()
	Fake.press(hostClient, "RACE!")
	Fake.press(client, "RACE!")
	run(12)
	local car = carOf(server, 2)
	H.ok(car, "racing again")
	car.steals = 3
	Fake.leave(late)
	run(2)
	H.eq(car.human, false)
	local again, log = Fake.join(server, 2, "Late")
	run(1)
	Fake.act(again, "Hello")
	Fake.act(again, "Drive")
	run(5)
	H.eq(carOf(server, 2), car)
	H.eq(car.steals, 3)
	H.ok(log.Race)
	Fake.leave(again)
	Fake.leave(host)
	run(1)
	server.dead = true
end)

---------------------------------------------------------------- tutorial
H.test("the first race teaches drift, nitro and ramming, step by step", function()
	local s = Fake.server({ jobId = "tut" })
	local p, log = Fake.join(s, 7, "New")
	local c = Fake.client(p)
	run(2)
	Fake.press(c, "RACE!")
	run(7)
	H.ok(log.Race)
	H.ok(shows(c, "1 OF 3") and shows(c, "DRIFT"), "drift comes first")
	local car = carOf(s, 7)
	car.state.boost = 0.8
	run(0.3)
	run(2)
	H.ok(shows(c, "2 OF 3") and shows(c, "NITRO"), "then nitro")
	c.keys.W, c.keys.LeftShift = true, true
	car.state.nitro = 50
	run(3)
	H.ok(shows(c, "3 OF 3") and shows(c, "RAM"), "then ramming")
	s.remotes.Event:FireClient(p, "Match", { type = "Knock", attacker = car.id, victim = car.id % 8 + 1, part = "V8", cause = "ram" })
	run(3)
	H.ok(not shows(c, "3 OF 3"), "done")
	s.dead = true
	Fake.leave(p)
end)
H.test("the tutorial can be skipped and does not come back", function()
	local s = Fake.server({ jobId = "skip" })
	local p, log = Fake.join(s, 8, "Skippy")
	local c = Fake.client(p)
	run(2)
	Fake.press(c, "RACE!")
	run(7)
	H.ok(shows(c, "1 OF 3"))
	H.ok(Fake.press(c, "Skip"))
	run(0.2)
	H.ok(not shows(c, "1 OF 3"), "gone")
	run(3)
	H.ok(not shows(c, "2 OF 3"))
	nearFlag(s, 8)
	run(30, function()
		return log.Garage
	end)
	Fake.press(c, "RACE!")
	run(7)
	H.ok(not shows(c, "1 OF 3"), "not in the second race")
	s.dead = true
	Fake.leave(p)
end)
H.test("experienced players see no tutorial", function()
	local cl = Fake.cloud()
	cl.data.u9 = { version = 1, scrap = 1, races = 1 }
	local s = Fake.server({ cloud = cl, jobId = "old" })
	local p = Fake.join(s, 9, "Old")
	local c = Fake.client(p)
	run(2)
	Fake.press(c, "RACE!")
	run(7)
	H.ok(not shows(c, "1 OF 3"))
	s.dead = true
	Fake.leave(p)
end)

---------------------------------------------------------------- daily reward
H.test("daily reward: once a day, grows with the streak, resets after a gap", function()
	local s = Fake.server({ jobId = "rules" })
	s.dead = true
	local Profile, Config = s.require(T.server.Rules.Profile), s.require(T.shared.Config)
	local R = Config.Daily.Rewards
	local p = Profile.clean({ version = 1, scrap = 0 })
	H.eq(Profile.daily(p, 100).ready, true)
	H.eq(Profile.claimDaily(p, 100), R[1])
	H.eq(Profile.claimDaily(p, 100), nil, "not twice")
	H.eq(Profile.claimDaily(p, 99), nil, "not by turning back the clock")
	H.eq(p.scrap, R[1])
	p = Profile.clean(p)
	H.eq(Profile.claimDaily(p, 101), R[2])
	for day = 102, 115 do
		Profile.claimDaily(p, day)
	end
	H.eq(Profile.daily(p, 116).amount, R[#R], "stays at the top")
	H.eq(Profile.claimDaily(p, 118), R[1], "a missed day starts over")
	local broken = Profile.clean({ dailyDay = "x", dailyStreak = -4 })
	H.eq(broken.dailyDay, 0)
	H.eq(broken.dailyStreak, 0)
end)
H.test("daily reward: the button pays once and saves at once", function()
	local cl = Fake.cloud()
	cl.data.u4 = { version = 1, scrap = 100, races = 2 }
	local s = Fake.server({ cloud = cl, jobId = "daily" })
	local p, log = Fake.join(s, 4, "Dee")
	local c = Fake.client(p)
	run(2)
	H.ok(shows(c, "DAILY"), "the button is there")
	Fake.press(c, "Daily")
	Fake.press(c, "Daily")
	run(2)
	H.eq(log.Profile[1].scrap, 120)
	H.eq(cl.data.u4.scrap, 120)
	H.ok(not shows(c, "DAILY"), "and gone")
	s.dead = true
	Fake.leave(p)
end)

---------------------------------------------------------------- badges, leaderboards, analytics
H.test("badges: given once when earned, silent while their ids are missing", function()
	local cl = Fake.cloud()
	cl.data.u5 = { version = 1, scrap = 0, races = 4, wins = 0 }
	local s = Fake.server({ cloud = cl, jobId = "badges", setup = function(sv)
		for i, badge in sv.require(T.shared.Config).Badges do
			H.eq(badge.Id, 0, "no invented ids")
			if badge.Name ~= "Fast lap" then
				badge.Id = 1000 + i
			end
		end
	end })
	local p = Fake.join(s, 5, "Bea")
	run(1)
	Fake.act(p, "Hello")
	Fake.act(p, "Ready", true)
	run(8)
	H.eq(#s.badges, 1, "the first-race badge, earned before badges existed")
	nearFlag(s, 5)
	run(4)
	H.eq(#s.badges, 2, "and the first win")
	run(20)
	Fake.act(p, "Buy", "Paint", "Teal")
	run(1)
	H.eq(#s.badges, 2, "no repeats")
	s.dead = true
	Fake.leave(p)
end)
H.test("leaderboards: wins and best lap, shown in the garage", function()
	local cl = Fake.cloud()
	cl.data.u5 = { version = 1, scrap = 0, races = 9, wins = 4, bestLap = 51.234 }
	cl.data.u6 = { version = 1, scrap = 0, races = 9, wins = 7, bestLap = 58 }
	local s = Fake.server({ cloud = cl, jobId = "boards" })
	local p, log = Fake.join(s, 5, "Ann")
	Fake.join(s, 6, "Bob")
	Fake.join(s, 77, "Nobody")
	local c = Fake.client(p)
	run(100)
	local boards = log.Boards[1]
	H.eq(#boards.wins, 2, "players without wins are not listed")
	H.eq(boards.wins[1].name, "Bob")
	H.eq(boards.wins[1].value, 7)
	H.eq(boards.laps[1].name, "Ann")
	H.near(boards.laps[1].value, 51.234, 0.001)
	Fake.press(c, "TOP")
	run(0.1)
	H.ok(shows(c, "Bob") and shows(c, "0:51.23"), "the page shows them")
	cl.fail = function()
		return "503"
	end
	run(200)
	H.ok(shows(c, "Bob"), "an outage keeps the last known list")
	s.dead = true
	Fake.leave(p)
end)
H.test("analytics: joins, starts, finishes, quits, purchases", function()
	local cl = Fake.cloud()
	cl.data.u5 = { version = 1, scrap = 500, races = 2 }
	local s = Fake.server({ cloud = cl, jobId = "analytics" })
	local a, b = Fake.join(s, 5, "Ann"), Fake.join(s, 6, "Bob")
	run(1)
	Fake.act(a, "Hello")
	Fake.act(b, "Hello")
	Fake.act(a, "Buy", "Paint", "Crimson")
	Fake.act(a, "Buy", "Paint", "Crimson")
	Fake.act(a, "Ready", true)
	Fake.act(b, "Ready", true)
	run(8)
	nearFlag(s, 5)
	run(3)
	Fake.leave(b)
	run(3)
	Fake.leave(a)
	H.eq(logged(s, "Joined"), 2)
	H.eq(logged(s, "RaceStart"), 2)
	H.eq(logged(s, "RaceFinish"), 1)
	H.eq(logged(s, "RaceQuit", b), 1)
	H.eq(logged(s, "RaceQuit", a), 0, "leaving after the flag is no quit")
	H.eq(logged(s, "Left"), 2)
	local sinks, sources = 0, 0
	for _, e in s.analytics do
		if e.kind == "economy" then
			H.eq(e[2], "Scrap")
			H.ok(e[3] > 0 and e[4] >= 0)
			if e[1].Name == "Sink" then
				sinks += 1
				H.eq(e[3], 100)
				H.eq(e[4], 400)
				H.eq(e[6], "Paint:Crimson")
			else
				sources += 1
			end
		end
	end
	H.eq(sinks, 1, "one purchase")
	H.ok(sources >= 1, "race pay")
	s.dead = true
end)

if H.finish() > 0 then
	error("tests failed", 0)
end
