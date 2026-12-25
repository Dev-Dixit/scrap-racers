-- Compact network packets built on buffers. Decoders return nil for anything malformed.

local CarSim = require(script.Parent.CarSim)

local Protocol = {}

local FIELDS = CarSim.Fields
local CAR_BYTES = 4 + #FIELDS * 4 + 3
Protocol.CarBytes = CAR_BYTES

local function isNumber(v)
	return type(v) == "number" and v == v and math.abs(v) < math.huge
end

local function packInput(b, at, input)
	buffer.writei8(b, at, math.round(math.clamp(input.throttle, -1, 1) * 127))
	buffer.writei8(b, at + 1, math.round(math.clamp(input.steer, -1, 1) * 127))
	buffer.writeu8(b, at + 2, (input.drift and 1 or 0) + (input.nitro and 2 or 0) + (input.reset and 4 or 0))
end

local function unpackInput(b, at)
	local bits = buffer.readu8(b, at + 2)
	return {
		throttle = math.clamp(buffer.readi8(b, at) / 127, -1, 1),
		steer = math.clamp(buffer.readi8(b, at + 1) / 127, -1, 1),
		drift = bit32.btest(bits, 1),
		nitro = bit32.btest(bits, 2),
		reset = bit32.btest(bits, 4),
	}
end

-- what the server will see after quantisation; the client predicts with exactly this
function Protocol.quantise(input)
	local b = buffer.create(3)
	packInput(b, 0, input)
	return unpackInput(b, 0)
end

-- inputs: oldest first, the last one has sequence number `seq`
function Protocol.encodeInputs(seq, inputs)
	local b = buffer.create(5 + #inputs * 3)
	buffer.writeu32(b, 0, seq)
	buffer.writeu8(b, 4, #inputs)
	for i, input in inputs do
		packInput(b, 5 + (i - 1) * 3, input)
	end
	return b
end

function Protocol.decodeInputs(b, maxInputs)
	if typeof(b) ~= "buffer" or buffer.len(b) < 8 then
		return nil
	end
	local seq, n = buffer.readu32(b, 0), buffer.readu8(b, 4)
	if n < 1 or n > maxInputs or buffer.len(b) ~= 5 + n * 3 or seq < n then
		return nil
	end
	local inputs = {}
	for i = 1, n do
		inputs[i] = unpackInput(b, 5 + (i - 1) * 3)
	end
	return seq, inputs
end

-- cars: array of { id, state, input, loadout (packed), pace }
function Protocol.encodeSnapshot(tick, ack, cars)
	local b = buffer.create(9 + #cars * CAR_BYTES)
	buffer.writeu32(b, 0, tick)
	buffer.writeu32(b, 4, ack)
	buffer.writeu8(b, 8, #cars)
	local at = 9
	for _, car in cars do
		local s = car.state
		buffer.writeu8(b, at, car.id)
		buffer.writeu8(b, at + 1, car.loadout)
		buffer.writeu8(b, at + 2, math.clamp(math.round(car.pace * 200), 0, 255))
		buffer.writeu8(
			b,
			at + 3,
			s.mode
				+ (s.drift + 1) * 4
				+ (s.grounded and 16 or 0)
				+ (s.burning and 32 or 0)
				+ (s.short and 64 or 0)
				+ (s.sand and 128 or 0)
		)
		at += 4
		for i, field in FIELDS do
			buffer.writef32(b, at + (i - 1) * 4, s[field])
		end
		at += #FIELDS * 4
		packInput(b, at, car.input)
		at += 3
	end
	return b
end

function Protocol.setAck(b, ack)
	buffer.writeu32(b, 4, ack)
end

function Protocol.decodeSnapshot(b)
	if typeof(b) ~= "buffer" or buffer.len(b) < 9 then
		return nil
	end
	local n = buffer.readu8(b, 8)
	if buffer.len(b) ~= 9 + n * CAR_BYTES then
		return nil
	end
	local out = { tick = buffer.readu32(b, 0), ack = buffer.readu32(b, 4), cars = {} }
	local at = 9
	for i = 1, n do
		local bits = buffer.readu8(b, at + 3)
		local s = {
			mode = bits % 4,
			drift = math.floor(bits / 4) % 4 - 1,
			grounded = bit32.btest(bits, 16),
			burning = bit32.btest(bits, 32),
			short = bit32.btest(bits, 64),
			sand = bit32.btest(bits, 128),
		}
		local car = {
			id = buffer.readu8(b, at),
			loadout = buffer.readu8(b, at + 1),
			pace = buffer.readu8(b, at + 2) / 200,
			state = s,
		}
		at += 4
		for k, field in FIELDS do
			s[field] = buffer.readf32(b, at + (k - 1) * 4)
		end
		at += #FIELDS * 4
		car.input = unpackInput(b, at)
		at += 3
		out.cars[i] = car
	end
	return out
end

Protocol.isNumber = isNumber

return Protocol
