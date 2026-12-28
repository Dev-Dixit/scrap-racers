-- Places that both the world builder and the players' cameras need to know about.

local Track = require(script.Parent.Track)

local Layout = {}

-- The garage stands on the infield beside the start straight, its open side facing the road.
do
	local x, y, z, tx, tz = Track.point(150, -86)
	Layout.Garage = { x = x, y = y, z = z, yaw = math.atan2(tz, -tx) } -- yaw looks at the road
end

-- River crossing, in world coordinates (the river runs along x).
do
	local _, _, from = Track.point(Track.GapFrom, 0)
	local _, _, to = Track.point(Track.GapTo, 0)
	Layout.River = { z = (from + to) / 2, half = math.abs(to - from) / 2, west = -1150, east = -720 }
end

return Layout
