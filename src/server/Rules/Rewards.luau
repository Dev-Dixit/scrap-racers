-- How much scrap a race pays. The same for solo and multiplayer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Rewards = {}

-- result: { position, finished, steals, bestLapOfRace, firstRace }
function Rewards.forRace(result)
	local R = Config.Rewards
	local lines = {}
	local total = 0
	local function add(label, amount)
		if amount > 0 then
			table.insert(lines, { label = label, amount = amount })
			total += amount
		end
	end
	if result.finished then
		add("Finish", R.Finish[math.clamp(result.position, 1, #R.Finish)])
	else
		add("Took part", R.DidNotFinish)
	end
	add("Parts knocked off", math.min(result.steals * R.PerSteal, R.MaxStealBonus))
	if result.finished and result.bestLapOfRace then
		add("Fastest lap", R.BestLapBonus)
	end
	if result.finished and result.firstRace then
		add("First race bonus", R.FirstRaceBonus)
	end
	return total, lines
end

return Rewards
