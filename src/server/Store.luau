-- Saves profiles. A lock stops two servers from writing the same profile; if data cannot be
-- loaded safely the player still plays, but nothing is saved, so good data is never overwritten.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Profile = require(script.Parent.Rules.Profile)

local S = Config.Saving
local LOCK_TIME = S.AutosaveEvery * 3
local SERVER_ID = game.JobId ~= "" and game.JobId or "studio"

local Store = {}

local ok, store = pcall(function()
	return DataStoreService:GetDataStore(S.StoreName)
end)
if not ok then
	warn("[Scrap Racers] Saving is off: " .. tostring(store))
	store = nil
end

local function key(userId)
	return "u" .. userId
end

local function lockedByOther(data)
	local lock = type(data) == "table" and data.lock
	return type(lock) == "table" and lock.id ~= SERVER_ID and type(lock.at) == "number" and os.time() - lock.at < LOCK_TIME
end

-- Returns the profile and whether it may be saved later.
function Store.load(userId)
	if not store then
		return Profile.new(), false
	end
	local tries = S.Retries + 3 -- the extra tries wait for the last server to let go
	for attempt = 1, tries do
		local busy = false
		local done, data = pcall(function()
			return store:UpdateAsync(key(userId), function(old)
				if lockedByOther(old) then
					busy = true
					return nil
				end
				busy = false
				local new = Profile.clean(old)
				new.lock = { id = SERVER_ID, at = os.time() }
				return new
			end)
		end)
		if done and data and not busy then
			return Profile.clean(data), true
		end
		if not done and RunService:IsStudio() then
			warn("[Scrap Racers] Studio cannot reach saves (enable API access in Game Settings to test them).")
			break
		end
		if attempt < tries then
			task.wait(S.RetryDelay * attempt)
		end
	end
	return Profile.new(), false
end

-- `release` lets the next server take over.
function Store.save(userId, profile, release)
	if not store then
		return false
	end
	for attempt = 1, S.Retries do
		local done, err = pcall(function()
			store:UpdateAsync(key(userId), function(old)
				if lockedByOther(old) then
					return nil -- someone else owns this profile now
				end
				local new = Profile.clean(profile)
				new.lock = not release and { id = SERVER_ID, at = os.time() } or nil
				return new
			end)
		end)
		if done then
			return true
		end
		warn("[Scrap Racers] Save failed: " .. tostring(err))
		if attempt < S.Retries then
			task.wait(S.RetryDelay * attempt)
		end
	end
	return false
end

return Store
