-- Driver levels. Every race pays its scrap a second time as experience.

local Config = require(script.Parent.Config)
local L = Config.Levels

local Levels = {}

-- experience needed to go from this level to the next
function Levels.cost(level)
	return L.First + (level - 1) * L.Growth
end

-- Returns the level, the experience inside it and what the next one costs (nil at the top).
function Levels.of(xp)
	local level = 1
	while level < L.Max and xp >= Levels.cost(level) do
		xp -= Levels.cost(level)
		level += 1
	end
	return level, xp, level < L.Max and Levels.cost(level) or nil
end

return Levels
