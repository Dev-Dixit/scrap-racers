-- What a player owns, and the shop rules. Pure logic, no saving in here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)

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
		part = "", -- equipped starting part, "" for none
		races = 0,
		wins = 0,
		steals = 0,
		bestLap = 0,
		dailyDay = 0, -- the last day the daily reward was taken, counted from 1970
		dailyStreak = 0,
	}
end

local function find(list, id)
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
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
	for id in type(raw.paints) == "table" and raw.paints or {} do
		if find(Config.Shop.Paint, id) then
			p.paints[id] = true
		end
	end
	for id in type(raw.trails) == "table" and raw.trails or {} do
		if find(Config.Shop.Trail, id) then
			p.trails[id] = true
		end
	end
	for id in type(raw.parts) == "table" and raw.parts or {} do
		if PartCatalog.Parts[id] then
			p.parts[id] = true
		end
	end
	if p.paints[raw.paint] then
		p.paint = raw.paint
	end
	if p.trails[raw.trail] then
		p.trail = raw.trail
	end
	if p.parts[raw.part] then
		p.part = raw.part
	end
	return p
end

local function lookup(profile, kind, id)
	if kind == "Paint" then
		local item = find(Config.Shop.Paint, id)
		return item and item.Price, profile.paints
	elseif kind == "Trail" then
		local item = find(Config.Shop.Trail, id)
		return item and item.Price, profile.trails
	elseif kind == "Part" then
		return Config.Shop.StartPartPrice[id], profile.parts
	end
	return nil, nil
end

-- Returns success and a short message.
function Profile.buy(profile, kind, id)
	local price, owned = lookup(profile, kind, id)
	if not price then
		return false, "Not for sale"
	end
	if owned[id] then
		return false, "Already yours"
	end
	if profile.scrap < price then
		return false, "Not enough scrap"
	end
	profile.scrap -= price
	owned[id] = true
	Profile.equip(profile, kind, id)
	return true, "Bought", price
end

function Profile.equip(profile, kind, id)
	if kind == "Part" and id == "None" then
		profile.part = ""
		return true, "Bare buggy"
	end
	local price, owned = lookup(profile, kind, id)
	if not price or not owned[id] then
		return false, "Not owned"
	end
	if kind == "Paint" then
		profile.paint = id
	elseif kind == "Trail" then
		profile.trail = id
	else
		profile.part = id
	end
	return true, "Fitted"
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
