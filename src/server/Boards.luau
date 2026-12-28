-- The all-time leaderboards: most wins and fastest lap.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local B = Config.Boards
local Boards = { latest = { wins = {}, laps = {} } }
local names = {}
local sent = {} -- what this server last wrote, so that unchanged numbers cost nothing

-- ordered stores hold whole numbers only: laps are kept in milliseconds
local BOARDS = {
	wins = {
		store = B.WinsStore, ascending = false,
		number = function(profile)
			return profile.wins
		end,
		show = function(n)
			return n
		end,
	},
	laps = {
		store = B.LapsStore, ascending = true,
		number = function(profile)
			return math.floor(profile.bestLap * 1000 + 0.5)
		end,
		show = function(n)
			return n / 1000
		end,
	},
}

function Boards.post(userId, profile)
	local mine = sent[userId] or {}
	sent[userId] = mine
	for id, board in BOARDS do
		local number = board.number(profile)
		if number > 0 and mine[id] ~= number then
			local ok = pcall(function()
				DataStoreService:GetOrderedDataStore(board.store):SetAsync(tostring(userId), number)
			end)
			if ok then
				mine[id] = number
			end
		end
	end
end

function Boards.forget(userId)
	sent[userId] = nil
end

local function nameOf(userId)
	if not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return "Player " .. userId
		end
		names[userId] = name
	end
	return names[userId]
end

-- Reads both boards. Returns true if anything arrived; on trouble the old lists stay.
function Boards.refresh()
	local fresh = false
	for id, board in BOARDS do
		local ok, page = pcall(function()
			return DataStoreService:GetOrderedDataStore(board.store):GetSortedAsync(board.ascending, B.Size):GetCurrentPage()
		end)
		if ok then
			local list = {}
			for i, entry in page do
				list[i] = { name = nameOf(tonumber(entry.key)), value = board.show(entry.value) }
			end
			Boards.latest[id] = list
			fresh = true
		end
	end
	return fresh
end

return Boards
