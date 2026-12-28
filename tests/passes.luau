-- Game passes: bought looks, live ownership, trials and refunds, Roblox not answering. Nothing is really bought here.
local H = require("./harness")
local Fake = require("./fakeRoblox")
local T = Fake.tree
local run = Fake.run

local IDS = { Supporter = 11, Desert = 12, Neon = 13 }
local function fill(req)
	for _, pass in req(T.shared.Config).Passes do
		pass.Id = IDS[pass.Key]
	end
end
local cloud = Fake.cloud()
cloud.data.u1 = { version = 1, scrap = 500, races = 3, paints = { Teal = true, Royal = true }, paint = "Teal" }
local server = Fake.server({ cloud = cloud, jobId = "passes", setup = function(s)
	fill(s.require)
end })
local market = server.market
local Profile, Shop = server.require(T.server.Rules.Profile), server.require(T.shared.Shop)

H.test("what is in the passes: as promised, looks only", function()
	local function count(key)
		local n = {}
		for _, entry in Shop.inside(key) do
			n[entry[1]] = (n[entry[1]] or 0) + 1
		end
		return `{n.Paint or 0} {n.Trail or 0} {n.Topper or 0} {n.Finish or 0}`
	end
	H.eq(count("Supporter"), "1 1 1 1")
	H.eq(count("Desert"), "3 0 2 1")
	H.eq(count("Neon"), "3 2 0 1")
	for _, item in Shop.items("Paint", {}) do
		H.ok(not item.Pass, "not on the scrap pages")
	end
end)

H.test("a look needs the pass; one that ran out shows as plain but stays chosen", function()
	local p = Profile.clean({ paints = { Royal = true, Teal = true }, paint = "Royal", passes = { Supporter = true }, xp = 0 })
	H.eq(p.paints.Royal, nil, "never saved as owned")
	H.eq(p.passes, nil)
	H.eq(p.paint, "Royal", "still chosen")
	H.eq(Shop.look(p, {}).paint, "Rust")
	H.eq(Shop.look(p, {}).gold, nil)
	H.eq(Shop.look(p, { Supporter = true }).paint, "Royal")
	H.eq(Shop.look(p, { Supporter = true }).gold, true)
	H.eq(Shop.look(p, { Neon = true }).gold, nil)
	p.scrap = 1e6
	local ok, why = Profile.buy(p, "Paint", "NeonPink")
	H.ok(not ok and why:find("pass"), why)
	H.ok(not Profile.equip(p, {}, "Paint", "NeonPink"))
	H.ok(not Profile.equip(p, { Desert = true }, "Paint", "NeonPink"), "the wrong pass")
	H.ok(Profile.equip(p, { Neon = true }, "Paint", "NeonPink"))
end)

local a, logA = Fake.join(server, 1, "Ann")
local ca = Fake.client(a, { setup = function(c)
	fill(c.require)
end })
local b, logB = Fake.join(server, 2, "Bo")
local cb = Fake.client(b) -- its passes have no ids
run(2)

H.test("a slow answer from before a purchase does not undo it", function()
	market.owned["3:12"] = true
	market.slow = 2 -- the check at the door takes 2 s per pass
	local c, logC = Fake.join(server, 3, "Cy")
	run(0.2)
	Fake.act(c, "Hello")
	run(0.5)
	market.finished:Fire(c, 11, true)
	run(0.2)
	market.owned["3:11"] = true
	run(5.5)
	H.eq(logC.Passes[1].Supporter, true, "the new one")
	run(8)
	H.eq(logC.Passes[1].Supporter, true, "still")
	H.eq(logC.Passes[1].Desert, true, "and the old one")
	market.slow = nil
	Fake.leave(c)
end)

H.test("without ids there is no ROBUX page; with ids it shows Roblox's price", function()
	H.ok(not Fake.finds(cb, "ROBUX"))
	H.ok(Fake.press(ca, "ROBUX"))
	run(0.2)
	H.ok(Fake.finds(ca, "111 Robux") and Fake.finds(ca, "113 Robux"))
end)

H.test("cancelling gives nothing; buying works at once", function()
	Fake.press(ca, "PassNeon")
	H.eq(ca.prompted, 13)
	market.finished:Fire(a, 13, false)
	run(0.3)
	H.eq(logA.Passes[1].Neon, nil)
	Fake.act(a, "Equip", "Paint", "NeonPink")
	run(0.3)
	H.eq(logA.Profile[1].paint, "Teal")
	market.finished:Fire(a, 999, true) -- somebody else's pass
	run(0.3)
	H.eq(next(logA.Passes[1]), nil)
	market.owned["1:13"] = true
	market.finished:Fire(a, 13, true)
	run(0.3)
	H.eq(logA.Passes[1].Neon, true)
	H.eq(logA.Shop[1], true)
	H.ok(Fake.finds(ca, "YOURS"))
	ca.prompted = nil
	Fake.press(ca, "PassNeon")
	H.eq(ca.prompted, nil, "no second sale")
	Fake.act(a, "Equip", "Paint", "NeonPink")
	run(0.3)
	H.eq(logA.Profile[1].paint, "NeonPink")
	H.eq(logA.Profile[1].scrap, 500, "no scrap spent or given")
end)

local function entryOf(log, key)
	for _, entry in log.Race[1] do
		if entry.key == key then
			return entry
		end
	end
	return nil
end
H.test("others see the bought look and the gold name", function()
	market.owned["1:11"] = true
	market.finished:Fire(a, 11, true)
	run(0.2)
	Fake.press(ca, "RACE!")
	Fake.press(cb, "RACE!")
	run(3)
	local seen = entryOf(logB, 1)
	H.eq(seen.paint, "NeonPink")
	H.eq(seen.gold, true)
	H.eq(entryOf(logB, 2).gold, nil)
	for _, entry in logB.Race[1] do
		local item = Shop.find("Paint", entry.paint)
		H.ok(entry.key or not item.Pass, "bots wear no bought looks")
	end
end)

H.test("a refund or the end of a trial takes the look away after the race", function()
	market.owned["1:13"] = nil
	server.match.phase = "Done"
	run(16)
	H.eq(logA.Passes[1].Neon, nil)
	H.eq(logA.Passes[1].Supporter, true)
	Fake.act(a, "Ready", true)
	Fake.act(b, "Ready", true)
	run(3)
	H.eq(entryOf(logB, 1).paint, "Rust")
end)

H.test("Roblox not answering takes nothing away", function()
	market.fail = true
	server.match.phase = "Done"
	run(16)
	H.eq(logA.Passes[1].Supporter, true)
	market.fail = false
end)

H.test("a lost save or another server does not lose a purchase", function()
	Fake.leave(a)
	run(2)
	cloud.data.u1 = nil
	local again = Fake.join(server, 1, "Ann")
	run(1)
	Fake.act(again, "Hello")
	run(1)
	H.eq(server.events[again].Passes[1].Supporter, true)
	Fake.leave(again)
end)
server.dead = true
Fake.leave(b)

if H.finish() > 0 then
	error("tests failed", 0)
end
