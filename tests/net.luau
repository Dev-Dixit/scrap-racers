-- Prediction against a real match over a bad connection, plus packet and input-queue checks.
local H = require("./harness")
local g = H.fresh()
local Config, Match = g.require(g.shared.Config), g.require(g.server.Match)
local Protocol, Predict = g.require(g.shared.Protocol), g.require(g.shared.Predict)
local InputQueue = g.require(g.server.Rules.InputQueue)

local function rng(seed)
	return function()
		seed = (seed * 48271 + 11) % 2147483647
		return seed / 2147483647
	end
end

-- Plays one race with delay (steps, one way) and packet loss. Returns visual jump statistics.
local function play(delay, loss, seconds, alone, resetEvery)
	local random, dice = rng(5), rng(99)
	local queue = InputQueue.new()
	local entrants = { { name = "me", human = true, key = 1, getInput = function() return queue:pop() end } }
	for i = 2, alone and 1 or 8 do
		entrants[i] = { name = "b" .. i, style = Config.BotStyles[(i - 1) % 7 + 1] }
	end
	local match = Match.new(entrants, { random = random })
	local client = Predict.new(1)
	local up, down = {}, {}
	-- a stand-in driver that steers from what the player sees
	local Bot = g.require(g.server.Bot)
	local driver = Bot.new(Config.BotStyles[5], rng(3))
	local worst, sum, n, pops = 0, 0, 0, 0
	for t = 1, seconds * 60 do
		if up[t] then
			for _, packet in up[t] do
				queue:push(Protocol.decodeInputs(packet, Config.Net.InputRedundancy))
			end
		end
		match:step()
		if t % Config.Net.SnapshotEvery == 0 and dice() >= loss then
			local b = Protocol.encodeSnapshot(match.tick, queue.ack, match.cars)
			H.ok(buffer.len(b) < 900, "snapshot fits an unreliable packet")
			down[t + delay] = b
		end
		if down[t] then
			client:apply(Protocol.decodeSnapshot(down[t]))
			local me = client.byId[1]
			local e = math.sqrt(me.ex ^ 2 + me.ez ^ 2)
			if t > 300 then
				worst, sum, n = math.max(worst, e), sum + e, n + 1
				if e > 3 then
					pops += 1
				end
			end
		end
		local me = client.byId[1]
		local input = Predict.Idle
		if me then
			input = driver:think({ state = me.state, loadout = me.loadout, id = 1 }, { pickups = {}, cars = {}, time = client.tick / 60 }, 1 / 60)
		end
		if resetEvery then
			input.reset = t % resetEvery == 0
		end
		local seq, inputs = client:advance(input)
		if seq and dice() >= loss then
			up[t + delay] = up[t + delay] or {}
			table.insert(up[t + delay], Protocol.encodeInputs(seq, inputs))
		end
		client:settle(1 / 60)
	end
	return worst, sum / n, pops, match, client
end

H.test("alone on a clean line, prediction is exact", function()
	local worst, _, _, match = play(4, 0, 60, true)
	print(string.format("        worst error %.4f studs", worst))
	H.ok(match.cars[1].state.dist > 2500, "the car actually drove")
	H.ok(worst < 0.6, "error " .. worst)
end)
H.test("resets are predicted like everything else", function()
	local worst, _, _, match = play(4, 0, 60, true, 600)
	print(string.format("        worst error %.4f studs", worst))
	H.ok(match.cars[1].state.dist > 1500, "the car actually drove")
	H.ok(worst < 0.6, "error " .. worst)
end)
H.test("full field, 130 ms round trip, 5% loss: small corrections only", function()
	local worst, mean, pops, match = play(4, 0.05, 120)
	print(string.format("        mean %.3f, worst %.1f studs, %d corrections above 3 studs", mean, worst, pops))
	H.ok(match.cars[1].state.dist > 5000, "the car actually drove")
	H.ok(mean < 1, "mean error " .. mean)
end)
H.test("snapshots older than the newest are ignored", function()
	local match = Match.new({ { name = "a" } }, { random = rng(1) })
	local c = Predict.new(1)
	match:step()
	local old = Protocol.encodeSnapshot(1, 0, match.cars)
	H.ok(c:apply(Protocol.decodeSnapshot(Protocol.encodeSnapshot(5, 0, match.cars))))
	H.eq(c:apply(Protocol.decodeSnapshot(old)), false)
end)
H.test("start tick matches the server", function()
	local match = Match.new({ { name = "a" } }, { random = rng(1) })
	repeat
		match:step()
	until match.phase == "Race"
	H.eq(match.tick, Predict.GoTick)
end)
H.test("input queue: order, repeats, overflow, starvation, silly numbers", function()
	local q = InputQueue.new()
	local function inp(v)
		return { throttle = v, steer = 0, drift = false, nitro = false, reset = false }
	end
	q:push(2, { inp(0.1), inp(0.2) })
	q:push(3, { inp(0.1), inp(0.2), inp(0.3) })
	H.eq(#q.items, 3)
	H.eq(q:pop().throttle, 0.1)
	H.eq(q.ack, 1)
	q:push(1e9, { inp(1) })
	H.eq(q.newest, 3)
	for s = 4, 40 do
		q:push(s, { inp(1) })
	end
	H.ok(#q.items <= Config.Net.MaxQueuedInputs)
	for _ = 1, 8 do
		q:pop()
	end
	H.eq(q:pop().throttle, 1, "repeats the last input")
	for _ = 1, 40 do
		q:pop()
	end
	H.eq(q:pop().throttle, 0, "lets go in the end")
end)
H.test("malformed packets are refused", function()
	H.eq(Protocol.decodeInputs("x", 6), nil)
	H.eq(Protocol.decodeInputs(buffer.create(3), 6), nil)
	H.eq(Protocol.decodeInputs(buffer.create(50), 6), nil)
	H.eq(Protocol.decodeSnapshot(buffer.create(30)), nil)
end)
if H.finish() > 0 then
	error("tests failed")
end
