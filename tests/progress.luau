-- Things to earn: catalogue, old saves, driver levels, daily goals, and looks that everybody sees.
local H = require("./harness")
local Fake = require("./fakeRoblox")
local T = Fake.tree
local run = Fake.run

local cloud = Fake.cloud()
cloud.data.u1 = { version = 1, scrap = 5000, races = 10, wins = 1, paints = { Teal = true, Bogus = true }, paint = "Teal", trails = { Dust = true } }
local server = Fake.server({ cloud = cloud, jobId = "progress" })
local need = server.require
local Config, Shop, Levels, Sounds = need(T.shared.Config), need(T.shared.Shop), need(T.shared.Levels), need(T.shared.Sounds)
local Profile = need(T.server.Rules.Profile)
local Toppers = need(T.client.Toppers)

H.test("catalogue: unique ids, promised prices, looks only", function()
	local total, cheapest = 0, math.huge
	for kind in Shop.Fields do
		if kind ~= "Part" then
			local seen = {}
			for _, item in Config.Shop[kind] do
				H.ok(not seen[item.Id], `{kind} {item.Id} twice`)
				seen[item.Id] = true
				total += item.Price
				if item.Price > 0 then
					cheapest = math.min(cheapest, item.Price)
				end
				H.ok(not item.Pass or item.Price == 0 and not item.Level, "passes never cost scrap")
				H.ok((item.Level or 1) <= Config.Levels.Max)
				H.ok(kind ~= "Topper" or item.Id == "None" or Toppers[item.Id], `{item.Id} has no model`)
				H.ok(kind ~= "Horn" or item.Id == "None" or Sounds["Horn" .. item.Id] ~= nil, `{item.Id} has no sound slot`)
			end
		end
	end
	local parts = 0
	for _, price in Config.Shop.StartPartPrice do
		parts += price
	end
	print(`        whole shop {total + parts} scrap, cheapest {cheapest}`)
	H.eq(parts, 2410, "no new performance parts, same prices")
	H.ok(total + parts > 22000 and total + parts < 23000)
end)

H.test("old saves keep everything and get a fair level; broken ones are repaired", function()
	local p = Profile.clean({ version = 1, scrap = 321, races = 10, paints = { Teal = true }, paint = "Teal", dailyStreak = 3 })
	H.eq(p.scrap, 321)
	H.eq(p.paint, "Teal")
	H.eq(p.dailyStreak, 3)
	H.eq(p.xp, 10 * Config.Levels.OldRace)
	H.eq(p.topper, "None")
	H.ok(p.horns.None and p.finishes.None and p.toppers.None)
	H.eq(Profile.clean({ races = 10, xp = 5 }).xp, 5, "the guess is made only once")
	local bad = Profile.clean({ toppers = { Nope = true }, topper = "Crown", horns = "x", goals = { Steal5 = "many", Hack = 4 }, xp = -5, goalDay = 0 / 0 })
	H.eq(bad.topper, "None")
	H.eq(bad.toppers.Nope, nil)
	H.eq(next(bad.goals), nil)
	H.ok(bad.xp >= 0 and bad.goalDay == bad.goalDay)
	local again = Profile.clean(Profile.clean({ toppers = { Duck = true }, topper = "Duck", xp = 77, goalDay = 9, goals = { Steal5 = 3 } }))
	H.eq(again.topper, "Duck")
	H.eq(again.xp, 77)
	H.eq(again.goals.Steal5, 3)
end)

H.test("levels: rising cost, exact borders, an end", function()
	H.eq((Levels.of(0)), 1)
	H.eq((Levels.of(Levels.cost(1) - 1)), 1)
	H.eq((Levels.of(Levels.cost(1))), 2)
	H.ok(Levels.cost(9) > Levels.cost(3))
	local top, _, more = Levels.of(1e9)
	H.eq(top, Config.Levels.Max)
	H.eq(more, nil)
end)

H.test("buying: level first, then money; horns without a sound are not sold", function()
	local p = Profile.new()
	p.scrap = 5000
	local ok, why = Profile.buy(p, "Topper", "Crown")
	H.ok(not ok and why:find("level 30"), why)
	H.eq(p.scrap, 5000)
	p.xp = 1e6
	H.ok(Profile.buy(p, "Topper", "Crown"))
	H.eq(p.scrap, 2500)
	H.eq(p.topper, "Crown")
	H.ok(not Profile.buy(p, "Topper", "Crown"), "only once")
	H.ok(Profile.equip(p, {}, "Topper", "None"))
	H.ok(not Profile.equip(p, {}, "Finish", "Goldrush"), "not owned")
	H.ok(not Profile.buy(p, "Fields", "x") and not Profile.equip(p, {}, "StartPartPrice", "V8"), "unknown kinds")
	for name in Sounds do
		if name:find("^Horn") then
			Sounds[name] = ""
		end
	end
	H.ok(not Profile.buy(p, "Horn", "Beep"))
	H.eq(#Shop.items("Horn"), 0, "not even shown")
	Sounds.HornBeep = "rbxassetid://1"
	H.eq(#Shop.items("Horn"), 2)
	H.ok(Profile.buy(p, "Horn", "Beep"))
end)

H.test("daily goals: three a day, paid once, new ones tomorrow", function()
	local p = Profile.new()
	local all = { races = 99, wins = 99, podium = 99, steals = 99, pickups = 99, drift = 999, boosts = 99, alley = 99 }
	local pay, start = 0, p.scrap
	for _, goal in Profile.goalsFor(p, 100, 7) do
		H.eq(goal.have, 0)
		pay += goal.pay
	end
	H.ok(pay >= 90 and pay <= 110, "about 100 a day")
	H.eq(#Profile.countGoals(p, 100, 7, {}), 0)
	H.eq(#Profile.countGoals(p, 100, 7, all), 3)
	H.eq(p.scrap, start + pay)
	H.eq(#Profile.countGoals(p, 100, 7, all), 0, "not twice")
	H.eq(Profile.goalsFor(p, 101, 7)[1].have, 0, "a new day starts from zero")
	H.eq(#Profile.countGoals(p, 101, 7, all), 3)
	for day = 1, 60 do -- any day and any id, Studio's negative ones too
		for _, id in { -1, 1, 123456789 } do
			H.eq(#Profile.goalsFor(p, day, id), 3)
		end
	end
	-- small steps add up
	local q, goal = Profile.new(), nil
	goal = Profile.goalsFor(q, 5, 1)[2]
	for i = 1, goal.need do
		H.eq(#Profile.countGoals(q, 5, 1, { [goal.stat] = 1 }), i == goal.need and 1 or 0)
	end
end)

H.test("every goal can be reached: its stat is counted in a race", function()
	local stats = { races = 1, wins = 1, podium = 1, steals = 1, pickups = 1, drift = 1, boosts = 1, alley = 1 }
	for _, list in Config.Goals do
		for _, goal in list.Choices do
			H.ok(stats[goal.Stat], goal.Id)
		end
	end
end)

---------------------------------------------------------------- in the game
local function carOf(id)
	for _, car in server.match.cars do
		if car.key == id then
			return car
		end
	end
	return nil
end
local a, logA = Fake.join(server, 1, "Ann")
local b, logB = Fake.join(server, 2, "Bo")
local ca, cb = Fake.client(a), Fake.client(b)
run(2)

H.test("bought looks arrive at the other players", function()
	for _, item in { { "Paint", "Wasp" }, { "Topper", "Duck" }, { "Finish", "Confetti" }, { "Horn", "Beep" } } do
		Fake.act(a, "Buy", item[1], item[2])
		run(0.3)
	end
	local mine = logA.Profile[1]
	H.eq(mine.topper, "Duck")
	H.eq(mine.paint, "Wasp")
	H.eq(mine.horn, "Beep")
	H.eq(mine.scrap, 5000 - 150 - 160 - 150 - 60)
	H.ok(Fake.finds(cb, "[5] Ann") or logB.Lobby[1].players[1].level == 5, "level in the lobby")
	Fake.press(ca, "RACE!")
	Fake.press(cb, "RACE!")
	run(3)
	local seen
	for _, entry in logB.Race[1] do
		if entry.key == 1 then
			seen = entry
		elseif not entry.human then
			H.eq(entry.level, nil, "bots have no level")
			H.ok(not (Shop.find("Paint", entry.paint) :: any).Level, "bots wear plain paints")
		end
	end
	H.eq(seen.topper, "Duck")
	H.eq(seen.finish, "Confetti")
	H.eq(seen.level, 5)
	local duck = 0
	for _, item in cb.workspace:GetDescendants() do
		if item:IsA("Model") and item.Name == "Topper" then
			duck += 1
		end
	end
	H.eq(duck, 1, "one car with something on its roof")
end)

H.test("the horn: heard by both, not faster than allowed, not without one", function()
	run(3)
	for _ = 1, 10 do
		Fake.act(a, "Horn")
	end
	Fake.act(b, "Horn")
	run(0.3)
	H.eq(ca.played("HornBeep"), 1)
	H.eq(cb.played("HornBeep"), 1)
end)

H.test("someone who arrives late sees the looks and brings their own", function()
	cloud.data.u3 = { version = 1, scrap = 0, races = 30, toppers = { Cone = true }, topper = "Cone" }
	local c, logC = Fake.join(server, 3, "Cy")
	run(1)
	Fake.act(c, "Hello")
	run(1)
	Fake.act(c, "Watch", 1)
	run(1)
	local duck = false
	for _, entry in logC.Race[1] do
		duck = duck or entry.topper == "Duck"
	end
	H.ok(duck, "the duck is in the late roster")
	Fake.act(c, "Drive")
	run(4)
	local car = carOf(3)
	H.ok(car, "driving")
	local roofs = 0
	for _, item in cb.workspace:GetDescendants() do
		roofs += item:IsA("Model") and item.Name == "Topper" and 1 or 0
	end
	H.eq(roofs, 2, "the duck and now the cone")
	Fake.leave(c)
end)

H.test("what happens in the race is counted", function()
	local car = carOf(1)
	local CarSim, Track = need(T.shared.CarSim), need(T.shared.Track)
	run(1)
	ca.keys.W = true
	run(4)
	ca.keys.W = nil
	car.count.boosts, car.count.drift = 0, 0
	local before = server.match:tally(car, 1, false)
	H.eq(before.races, 0, "not finished")
	H.eq(before.wins, 0)
	car.state.boost = 1
	server.match:updateCounts()
	server.match:updateCounts()
	H.eq(car.count.boosts, 1, "one boost counts once")
	car.state.boost, car.state.drift = 0, 1
	for _ = 1, 60 do
		server.match:updateCounts()
	end
	H.near(car.count.drift, 1, 0.01, "seconds, not ticks")
	-- to the flag, with everything today's goals ask for
	car.count = { pickups = 99, drift = 99, boosts = 99, alley = 99 }
	car.steals = 20
	local d = 3 * Track.Length - 40
	car.state = CarSim.new(d, 0)
	local s = car.state
	s.vx, s.vz = -math.sin(s.yaw) * 80, -math.cos(s.yaw) * 80
	car.racer.dist, car.racer.passed, car.racer.lap = d, 36, 3
end)

H.test("the flag pays goals and experience, and says so", function()
	local before = table.clone(logA.Profile[1])
	run(3)
	local reward, after = logA.Reward[1], logA.Profile[1]
	local goals, raced = 0, 0
	for _, line in reward.lines do
		if line.label == "Daily goal" then
			goals += line.amount
		else
			raced += line.amount
		end
	end
	H.ok(goals > 0, "a goal was paid")
	H.eq(reward.total, goals + raced)
	H.eq(after.scrap, before.scrap + goals + raced)
	H.eq(after.xp, before.xp + raced, "experience is for racing only")
	local paid = 0
	for _, goal in logA.Goals[1] do
		paid += goal.have >= goal.need and goal.pay or 0
	end
	H.eq(paid, goals, "the garage shows the same")
	H.eq(cloud.data.u1.xp or (cloud.data.u1.data or {}).xp, after.xp, "saved")
	local party = 0
	for _, item in cb.workspace:GetDescendants() do
		if item:IsA("ParticleEmitter") and item.Parent:IsA("Attachment") and item.Parent.Position.Y == 7 then
			party += 1
		end
	end
	H.eq(party, 1, "confetti on the other screen")
end)

server.dead = true
Fake.leave(a)
Fake.leave(b)

if H.finish() > 0 then
	error("tests failed", 0)
end
