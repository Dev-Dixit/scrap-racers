-- Runs whole races and prints what happened. Usage: lune run tests/races [count] [first seed]
local process = require("@lune/process")
local H = require("./harness")
local count, first = tonumber(process.args[1]) or 3, tonumber(process.args[2]) or 1
for seed = first, first + count - 1 do
	local g = H.fresh()
	local Config, Match = g.require(g.shared.Config), g.require(g.server.Match)
	local s = seed * 7919
	local function random()
		s = (s * 48271 + 11) % 2147483647
		return s / 2147483647
	end
	local tally = {}
	local entrants = {}
	for i = 1, 8 do
		entrants[i] = { name = "Bot" .. i, style = Config.BotStyles[(i - 1) % 7 + 1] }
	end
	local match = Match.new(entrants, { random = random, emit = function(e)
		local key = e.cause and e.type .. ":" .. e.cause or e.type
		tally[key] = (tally[key] or 0) + 1
	end })
	match.isOver = function(self)
		for _, car in self.cars do
			if not car.racer.finishTime then
				return self.raceTime > 420
			end
		end
		return true
	end
	local falls = 0
	local modes = {}
	while match.phase ~= "Done" do
		match:step()
		for i, car in match.cars do
			if car.state.mode == 2 and modes[i] ~= 2 then
				falls += 1
			end
			modes[i] = car.state.mode
		end
	end
	local laps = {}
	for _, r in match:results() do
		table.insert(laps, string.format("%.1f", r.bestLap or -1))
	end
	local bits = {}
	for k, v in tally do
		table.insert(bits, k .. "=" .. v)
	end
	table.sort(bits)
	print(`seed {seed}: race {math.floor(match.raceTime)}s, best laps {table.concat(laps, " ")}, falls {falls}, {table.concat(bits, " ")}`)
end
