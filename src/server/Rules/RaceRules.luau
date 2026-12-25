-- Checkpoints, laps and positions. Pure logic.
-- A racer's distance grows by one track length per lap and starts slightly below zero on the grid.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local RaceRules = {}

local MAX_JUMP = 120 -- no car can legally cover more than this between two updates

function RaceRules.newRacer(startDistance)
	return {
		passed = 0, -- checkpoints crossed in total; the first is the start line
		dist = startDistance,
		lap = 1,
		lapStart = 0,
		bestLap = nil,
		finishTime = nil,
	}
end

-- Returns "checkpoint", "lap", "finish" or nil.
function RaceRules.update(racer, distance, time, trackLength)
	if racer.finishTime then
		return nil
	end
	if distance - racer.dist > MAX_JUMP then
		return nil -- impossible leap: ignore it and keep the old distance
	end
	racer.dist = distance
	local spacing = trackLength / Config.Match.Checkpoints
	if distance < racer.passed * spacing then
		return nil
	end
	racer.passed += 1
	local count = racer.passed - 1 -- the start line itself does not count
	if count == 0 then
		racer.lapStart = time
		return "checkpoint"
	end
	if count % Config.Match.Checkpoints ~= 0 then
		return "checkpoint"
	end
	local lapTime = time - racer.lapStart
	racer.lapStart = time
	racer.lastLap = lapTime
	if not racer.bestLap or lapTime < racer.bestLap then
		racer.bestLap = lapTime
	end
	if count >= Config.Match.Laps * Config.Match.Checkpoints then
		racer.finishTime = time
		return "finish"
	end
	racer.lap += 1
	return "lap"
end

-- Sorts racers best first: finishers by time, then everyone else by distance.
function RaceRules.order(racers)
	local list = table.clone(racers)
	table.sort(list, function(a, b)
		if a.finishTime and b.finishTime then
			if a.finishTime ~= b.finishTime then
				return a.finishTime < b.finishTime
			end
		elseif a.finishTime or b.finishTime then
			return a.finishTime ~= nil
		end
		if a.dist ~= b.dist then
			return a.dist > b.dist
		end
		return (a.id or 0) < (b.id or 0)
	end)
	return list
end

return RaceRules
