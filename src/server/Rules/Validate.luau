-- Checks every message a player sends. Anything odd is rejected before it touches the game.

local Validate = {}

local ACTIONS = {
	Hello = {},
	Ready = { "boolean" },
	Buy = { "string", "string" },
	Equip = { "string", "string" },
	Daily = {},
	Watch = { "number" }, -- a car id
	Drive = {},
	Leave = {},
	Horn = {},
}
Validate.MaxText = 24

-- Returns the action name and clean arguments, or nil.
function Validate.action(...)
	local count = select("#", ...)
	local name = ...
	if type(name) ~= "string" or #name > Validate.MaxText then
		return nil
	end
	local shape = ACTIONS[name]
	if not shape or count ~= #shape + 1 then
		return nil
	end
	local args = { select(2, ...) }
	for i, kind in shape do
		if type(args[i]) ~= kind then
			return nil
		end
		if kind == "number" and not (args[i] >= 1 and args[i] <= 255 and args[i] % 1 == 0) then
			return nil
		end
		if kind == "string" and (#args[i] > Validate.MaxText or #args[i] == 0) then
			return nil
		end
	end
	return name, args
end

-- Token bucket: allows short bursts, blocks floods.
function Validate.limiter(perSecond, burst)
	local tokens, last = burst, nil
	return function(now)
		if last then
			tokens = math.min(burst, tokens + (now - last) * perSecond)
		end
		last = now
		if tokens < 1 then
			return false
		end
		tokens -= 1
		return true
	end
end

return Validate
