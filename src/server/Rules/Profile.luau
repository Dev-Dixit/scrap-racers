-- What a player owns, and the shop rules. Pure logic, no saving in here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Levels = require(ReplicatedStorage.Shared.Levels)
local Shop = require(ReplicatedStorage.Shared.Shop)

local Profile = {}

local MAX_SCRAP = 1e9

function Profile.new()
	return {
		version = Config.Saving.SchemaVersion,
		scrap = Config.Rewards.StartingScrap,
		paints = { Rust = true },
		trails = { None = true },
		parts = {},
		paint = "Rust",
		trail = "None",
		toppers = { None = true },
		finishes = { None = true },
		horns = { None = true },
		topper = "None",
		finish = "None",
		horn = "None",
		part = "", -- equipped starting part, "" for none
		races = 0,
		wins = 0,
		steals = 0,
		bestLap = 0,
		dailyDay = 0, -- the last day the daily reward was taken, counted from 1970
		dailyStreak = 0,
		xp = 0,
		goalDay = 0, -- the day the numbers in goals belong to
		goals = {},
	}
end

-- Repairs saved data of any shape into a valid profile.
function Profile.clean(raw)
	local p = Profile.new()
	if type(raw) ~= "table" then
		return p
	end
	local function count(key, fallback)
		local v = raw[key]
		if type(v) ~= "number" or v ~= v or v < 0 then
			return fallback
		end
		return math.min(v, MAX_SCRAP)
	end
	p.scrap = math.floor(count("scrap", p.scrap))
	p.races, p.wins, p.steals = count("races", 0), count("wins", 0), count("steals", 0)
	p.bestLap = count("bestLap", 0)
	p.dailyDay, p.dailyStreak = math.floor(count("dailyDay", 0)), math.floor(count("dailyStreak", 0))
	-- saves from before levels: a fair guess from the races driven
	p.xp = math.floor(count("xp", p.races * Config.Levels.OldRace))
	p.goalDay = math.floor(count("goalDay", 0))
	for _, list in Config.Goals do
		for _, goal in list.Choices do
			local have = type(raw.goals) == "table" and raw.goals[goal.Id]
			if type(have) == "number" and have > 0 then
				p.goals[goal.Id] = math.min(have :: number, MAX_SCRAP)
			end
		end
	end
	for kind, field in Shop.Fields do
		for id in type(raw[field[1]]) == "table" and raw[field[1]] or {} do
			local item = Shop.find(kind, id)
			if item and not item.Pass then
				p[field[1]][id] = true
			end
		end
		local fitted = raw[field[2]]
		local item = type(fitted) == "string" and Shop.find(kind, fitted)
		if item and (item.Pass or p[field[1]][fitted]) then -- passes are checked when the look is used
			p[field[2]] = fitted
		end
	end
	return p
end

-- Returns success, a short message and the price paid.
function Profile.buy(profile, kind, id)
	local item, field = Shop.find(kind, id), Shop.Fields[kind]
	if not item or not Shop.ready(kind, id) then
		return false, "Not for sale"
	end
	if item.Pass then
		return false, "Comes with a pass from the ROBUX page"
	end
	local owned = profile[field[1]]
	if owned[id] then
		return false, "Already yours"
	end
	if item.Level and Levels.of(profile.xp) < item.Level then
		return false, `Reach driver level {item.Level} first`
	end
	if profile.scrap < item.Price then
		return false, "Not enough scrap"
	end
	profile.scrap -= item.Price
	owned[id] = true
	Profile.equip(profile, {}, kind, id)
	return true, "Bought", item.Price
end

function Profile.equip(profile, passes, kind, id)
	if kind == "Part" and id == "None" then
		profile.part = ""
		return true, "Bare buggy"
	end
	local field = Shop.Fields[kind]
	if not field or not Shop.owns(profile, passes, kind, id) then
		return false, "Not owned"
	end
	profile[field[2]] = id
	return true, "Fitted"
end

-- Today's three goals: { id, text, stat, have, need, pay }
function Profile.goalsFor(profile, day, userId)
	local list = {}
	for tier, list_ in Config.Goals do
		local choices = list_.Choices
		local goal = choices[(day * 7 + userId + tier * 3) % #choices + 1]
		local have = profile.goalDay == day and profile.goals[goal.Id] or 0
		list[tier] = { id = goal.Id, text = goal.Text, stat = goal.Stat, have = math.min(have, goal.Need), need = goal.Need, pay = list_.Pay }
	end
	return list
end

-- Counts one race towards today's goals and pays those it completes. Returns the payments.
function Profile.countGoals(profile, day, userId, tally)
	if profile.goalDay ~= day then
		profile.goalDay, profile.goals = day, {}
	end
	local payments = {}
	for _, goal in Profile.goalsFor(profile, day, userId) do
		local new = goal.have + (tally[goal.stat] or 0)
		if goal.have < goal.need and new > goal.have then
			profile.goals[goal.id] = new
			if new >= goal.need then
				profile.scrap = math.min(MAX_SCRAP, profile.scrap + goal.pay)
				table.insert(payments, goal.pay)
			end
		end
	end
	return payments
end

-- What the daily reward would be on this day.
function Profile.daily(profile, day)
	local streak = day == profile.dailyDay + 1 and profile.dailyStreak + 1 or 1
	local list = Config.Daily.Rewards
	return { ready = day > profile.dailyDay, streak = streak, amount = list[math.min(streak, #list)] }
end

-- Returns the scrap paid, or nil if this day's reward is gone.
function Profile.claimDaily(profile, day)
	local offer = Profile.daily(profile, day)
	if not offer.ready then
		return nil
	end
	profile.dailyDay, profile.dailyStreak = day, offer.streak
	profile.scrap = math.min(MAX_SCRAP, profile.scrap + offer.amount)
	return offer.amount
end

function Profile.addRace(profile, reward, position, steals, bestLap)
	profile.scrap = math.min(MAX_SCRAP, profile.scrap + reward)
	profile.xp = math.min(MAX_SCRAP, profile.xp + reward)
	profile.races += 1
	profile.steals += steals
	if position == 1 then
		profile.wins += 1
	end
	if bestLap and (profile.bestLap == 0 or bestLap < profile.bestLap) then
		profile.bestLap = bestLap
	end
end

return Profile
