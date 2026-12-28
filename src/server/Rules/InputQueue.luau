-- One player's inputs: puts packets in order, ignores repeats, hands out one input per step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local InputQueue = {}
InputQueue.__index = InputQueue

local IDLE = { throttle = 0, steer = 0, drift = false, nitro = false, reset = false }
local STARVED = 30 -- steps without news before the car lets go of the throttle
local MAX_LEAP = 600 -- sequence numbers never honestly jump further than this

function InputQueue.new()
	return setmetatable({ items = {}, newest = 0, ack = 0, last = IDLE, dry = 0, low = math.huge, count = 0 }, InputQueue)
end

function InputQueue:push(seq, inputs)
	if seq <= self.newest or seq > self.newest + MAX_LEAP then
		return
	end
	for i, input in inputs do
		local n = seq - #inputs + i
		if n > self.newest then
			self.newest = n
			table.insert(self.items, { seq = n, input = input })
		end
	end
	while #self.items > Config.Net.MaxQueuedInputs do
		self:_take()
	end
end

function InputQueue:_take()
	local item = table.remove(self.items, 1)
	self.ack = item.seq
	-- a reset must survive even when its step is skipped
	if self.last.reset and self.skipped then
		item.input.reset = true
	end
	self.last = item.input
	self.skipped = true
end

function InputQueue:pop()
	self.low = math.min(self.low, #self.items)
	self.count += 1
	if self.count >= 60 then
		-- inputs that always wait in line are only delay: drop one
		if self.low > 3 then
			self:_take()
		end
		self.low, self.count = math.huge, 0
	end
	if #self.items > 0 then
		self:_take()
		self.skipped = false
		self.dry = 0
		return self.last
	end
	self.dry += 1
	if self.dry > STARVED then
		return IDLE
	end
	local l = self.last
	return { throttle = l.throttle, steer = l.steer, drift = l.drift, nitro = l.nitro, reset = false }
end

return InputQueue
