-- Plays a whole visit with the real server and the real client joined by a fake Roblox:
-- join, buy, race three laps, results, back to the garage, leave. Time is simulated.
local H = require("./harness")
local Fake = require("./fakeRoblox")

local cloud = Fake.cloud()
local server = Fake.server({ cloud = cloud, jobId = "test-server", world = true })
local player, log = Fake.join(server, 4242, "Tester")
local client = Fake.client(player)
local keys, seen = client.keys, log.count
local seat = { log = log }
local camera = client.workspace.CurrentCamera
local Track = client.require(Fake.tree.shared.Track)
local run = Fake.run
local function press(text)
	return Fake.press(client, text)
end
-- drives from the picture on screen: follow the road under the camera
local function drive()
	local at, look = camera.CFrame.Position, camera.CFrame.LookVector
	local s = Track.projectMain(at.X, at.Z)
	local x, _, z = Track.point(s + 75, 0)
	local dx, dz = x - at.X, z - at.Z
	local side = (look.X * dz - look.Z * dx) / math.sqrt(dx * dx + dz * dz)
	keys.W, keys.A, keys.D = true, side < -0.05, side > 0.05
	keys.LeftShift = math.abs(side) < 0.05
	return false
end

H.test("the garage opens and the profile arrives", function()
	run(6)
	H.ok(seen.Profile and seen.Lobby, "profile and lobby messages")
	H.eq(seat.log.Lobby[1].loading, false)
end)
H.test("buying: refused when poor", function()
	client.remotes.Action:FireServer("Buy", "Paint", "Teal")
	client.remotes.Action:FireServer("Buy", "Paint", 5)
	client.remotes.Action:FireServer("Nonsense")
	run(1)
	H.eq(seat.log.Shop[1], false)
	H.eq(seat.log.Shop[2], "Not enough scrap")
end)
H.test("the race button starts a race and the car drives to the flag", function()
	H.ok(press("RACE!"), "the button is there")
	H.ok(run(4, function() return seen.Race end), "race starts for a lone player")
	run(2)
	H.eq(camera.CFrame.X == camera.CFrame.X, true)
	H.ok(run(330, function() drive() return seen.Results end), "results arrive")
	local rows = seat.log.Results[1]
	local mine
	for i, r in rows do
		if r.key == 4242 then
			mine = r
			print(string.format("        finished %s in place %d, time %s, best lap %s, %d stolen", tostring(r.finished), i, tostring(r.time), tostring(r.bestLap), r.steals))
		end
	end
	H.eq(#rows, 8)
	H.ok(mine and mine.finished, "the player finished")
	H.ok(seen["Match:Pickup"] and seen["Match:Lap"] >= 2 and seen["Match:Go"] == 1, "race events")
	print(`        packets up to {Fake.biggest} bytes`)
	H.ok(Fake.biggest < 900, "fits unreliable packets")
end)
H.test("the reward is paid once and saved", function()
	local reward, profile = seat.log.Reward[1], seat.log.Profile[1]
	H.eq(profile.scrap, 50 + reward.total)
	H.eq(profile.races, 1)
	run(1)
	H.eq(cloud.data.u4242.scrap, profile.scrap)
end)
H.test("back to the garage, shopping works, a second race starts", function()
	H.ok(run(16, function() return seen.Garage end), "garage reopens")
	client.remotes.Action:FireServer("Buy", "Paint", "Teal")
	run(1)
	H.eq(seat.log.Shop[1], true)
	H.eq(seat.log.Profile[1].paint, "Teal")
	seen.Race = nil
	H.ok(press("RACE!"))
	H.ok(run(4, function() return seen.Race end), "second race")
	run(20, drive)
end)
H.test("leaving in the middle of a race saves and releases the lock", function()
	Fake.leave(player)
	run(3)
	H.eq(cloud.data.u4242.paint, "Teal")
	H.eq(cloud.data.u4242.lock, nil)
	H.ok(Fake.shutdown(server) < 1, "nothing left to wait for")
end)
if H.finish() > 0 then
	error("tests failed", 0)
end
