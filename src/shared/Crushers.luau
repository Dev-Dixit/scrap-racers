-- Crusher motion from the race clock, so server and players always agree.

local Config = require(script.Parent.Config)
local C = Config.Crushers

local Crushers = {}

-- Returns the gap under crusher `index` in studs, and its phase name.
function Crushers.gap(index, time)
	local t = (time + index * C.Cycle * 0.37) % C.Cycle
	local open = C.Cycle - C.Warn - C.Drop - C.Hold - C.Lift
	if t < open then
		return C.OpenHeight, "Open"
	end
	t -= open
	if t < C.Warn then
		return C.OpenHeight - 1.2 * math.abs(math.sin(t * 28)), "Warn"
	end
	t -= C.Warn
	if t < C.Drop then
		return C.OpenHeight * (1 - (t / C.Drop) ^ 2), "Drop"
	end
	t -= C.Drop
	if t < C.Hold then
		return 0, "Down"
	end
	t -= C.Hold
	return C.OpenHeight * (t / C.Lift), "Lift"
end

return Crushers
