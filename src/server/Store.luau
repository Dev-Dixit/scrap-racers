-- Saves profiles. Every visit takes a lock with its own token, and only the holder of that token
-- may write. If the lock is taken or the save service is down, loading keeps trying: a blank
-- profile is never used in place of one that could not be read.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.Config)
local Profile = require(script.Parent.Rules.Profile)

local S = Config.Saving

local Store = {}
local Session = {}
Session.__index = Session

local store: any = nil
local busy = 0 -- requests and unfinished saves right now

local function connect()
	if not store then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(S.StoreName)
		end)
		if not ok then
			return false, result
		end
		store = result
	end
	return true, nil
end

local function key(userId)
	return "u" .. userId
end

-- how many saves are still on their way; shutdown waits for zero
function Store.busy()
	return busy
end

function Store.session(userId)
	return setmetatable({
		userId = userId,
		token = game.JobId .. ":" .. HttpService:GenerateGUID(false),
		profile = nil :: any,
		held = false, -- true while this visit owns the save
	}, Session)
end

local function holder(data)
	local lock = type(data) == "table" and data.lock
	return type(lock) == "table" and lock or nil
end

function Session:_request(change)
	busy += 1
	local ok, result = pcall(function()
		return store:UpdateAsync(key(self.userId), change)
	end)
	busy -= 1
	return ok, result
end

-- Yields until the save is ours. `cancelled` is asked before every try.
-- Returns "ready", "cancelled", or "unsaved" (only in Studio without access to saves).
function Session:load(cancelled)
	local attempt = 0
	while not cancelled() do
		attempt += 1
		local connected, problem = connect()
		if connected then
			local taken = false
			local ok, data = self:_request(function(old)
				local lock = holder(old)
				-- our own token means an earlier try got through although it reported an error
				taken = lock ~= nil
					and lock.id ~= self.token
					and type(lock.at) == "number"
					and os.time() - lock.at < S.LockTime
				if taken then
					return nil
				end
				local new = Profile.clean(old)
				new.lock = { id = self.token, at = os.time() }
				return new
			end)
			if ok and data and not taken then
				self.profile, self.held = Profile.clean(data), true
				return "ready"
			end
			problem = not ok and data or nil
		end
		if problem then
			warn("[Scrap Racers] Could not load a save, trying again: " .. tostring(problem))
			if RunService:IsStudio() then
				warn("[Scrap Racers] Studio cannot reach saves. Turn on API access in Game Settings to test them.")
				self.profile = Profile.new()
				return "unsaved"
			end
		end
		task.wait(math.min(S.RetryDelay * attempt, S.MaxRetryDelay))
	end
	return "cancelled"
end

-- Writes the profile as it is now. `release` lets the next server take over.
-- Returns "saved", "failed", or "lost" when another server owns the save.
function Session:save(release)
	if not self.held then
		return "lost"
	end
	busy += 1
	local outcome = "failed"
	for attempt = 1, S.Retries do
		local mine = true
		local ok, problem = self:_request(function(old)
			local lock = holder(old)
			mine = lock ~= nil and lock.id == self.token
			if not mine then
				return nil
			end
			local new = Profile.clean(self.profile)
			new.lock = not release and { id = self.token, at = os.time() } or nil
			return new
		end)
		if ok then
			outcome = mine and "saved" or "lost"
			break
		end
		warn("[Scrap Racers] Save failed: " .. tostring(problem))
		if attempt < S.Retries then
			task.wait(S.RetryDelay * attempt)
		end
	end
	if outcome == "lost" or outcome == "saved" and release then
		self.held = false
	end
	busy -= 1
	return outcome
end

return Store
