-- The Rustbowl Canyon circuit as pure maths: a closed main loop plus the crusher-alley shortcut.
-- Everything (physics, bots, laps, world building, minimap) reads the road from here.

local Config = require(script.Parent.Config)

local Track = {}

local HALF = Config.Track.HalfWidth
local SHORT_HALF = Config.Track.ShortcutHalfWidth
local SPACING = Config.Track.SampleSpacing

-- Control points: x, z, road height. The loop closes itself.
local MAIN = {
	{ -330, 872, 20 },
	{ -120, 858, 20 },
	{ 110, 862, 20 },
	{ 330, 850, 20 },
	{ 560, 822, 21 },
	{ 760, 740, 26 },
	{ 890, 590, 34 },
	{ 935, 400, 43 },
	{ 890, 215, 50 },
	{ 770, 90, 54 },
	{ 610, 70, 54 },
	{ 480, 20, 51 },
	{ 370, -90, 47 },
	{ 215, -130, 44 },
	{ 40, -140, 41 },
	{ -90, -150, 40 },
	{ -190, -215, 40 },
	{ -285, -350, 40 },
	{ -420, -425, 40 },
	{ -565, -395, 40 },
	{ -650, -280, 40 },
	{ -735, -170, 40 },
	{ -800, -60, 40 },
	{ -815, 90, 42 },
	{ -800, 250, 46 },
	{ -790, 390, 37 },
	{ -760, 520, 34 },
	{ -660, 620, 32 },
	{ -610, 730, 27 },
	{ -510, 840, 22 },
}

local SHORTCUT = {
	{ -60, -147 },
	{ -120, -152 },
	{ -200, -160 },
	{ -320, -172 },
	{ -450, -176 },
	{ -580, -160 },
	{ -690, -110 },
	{ -765, -40 },
	{ -803, 40 },
}

-- the numbers above are a sketch; this stretches the whole circuit
local SCALE = Config.Track.Scale
for _, list in { MAIN, SHORTCUT } do
	for _, p in list do
		p[1] *= SCALE
		p[2] *= SCALE
	end
end

local GAP_FROM_Z, GAP_TO_Z = 262 * SCALE, 262 * SCALE + 108 -- the dry river, measured on the west side
local RAMP_LENGTH, RAMP_RISE = 100, 19

local function catmull(a, b, c, d, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
end

-- Turns control points into evenly spaced samples.
local function sample(points, closed)
	local n = #points
	local dense = {}
	local function at(i)
		if closed then
			return points[(i - 1) % n + 1]
		end
		return points[math.clamp(i, 1, n)]
	end
	for i = 1, closed and n or n - 1 do
		local a, b, c, d = at(i - 1), at(i), at(i + 1), at(i + 2)
		for k = 0, 39 do
			local t = k / 40
			table.insert(dense, {
				x = catmull(a[1], b[1], c[1], d[1], t),
				z = catmull(a[2], b[2], c[2], d[2], t),
				y = catmull(a[3] or 0, b[3] or 0, c[3] or 0, d[3] or 0, t),
			})
		end
	end
	local last = closed and dense[1] or { x = points[n][1], z = points[n][2], y = points[n][3] or 0 }
	table.insert(dense, last)

	local total, acc = 0, { 0 }
	for i = 2, #dense do
		local p, q = dense[i - 1], dense[i]
		total += math.sqrt((q.x - p.x) ^ 2 + (q.z - p.z) ^ 2)
		acc[i] = total
	end
	local count = math.floor(total / SPACING + 0.5)
	local out = {}
	local j = 1
	for i = 0, closed and count - 1 or count do
		local want = total * i / count
		while j < #dense - 1 and acc[j + 1] < want do
			j += 1
		end
		local p, q = dense[j], dense[j + 1]
		local f = math.clamp((want - acc[j]) / math.max(acc[j + 1] - acc[j], 1e-6), 0, 1)
		table.insert(out, { x = p.x + (q.x - p.x) * f, y = p.y + (q.y - p.y) * f, z = p.z + (q.z - p.z) * f })
	end
	-- true polyline distances and directions
	local s = 0
	for i, p in out do
		local q = out[i + 1] or (closed and out[1])
		p.s = s
		if q then
			local dx, dz = q.x - p.x, q.z - p.z
			p.len = math.sqrt(dx * dx + dz * dz)
			p.tx, p.tz = dx / p.len, dz / p.len
			s += p.len
		else
			p.len, p.tx, p.tz = 0, out[i - 1].tx, out[i - 1].tz
		end
	end
	return out, s
end

local main, length = sample(MAIN, true)
local short, shortLength = sample(SHORTCUT, false)
local COUNT = #main

Track.Main = main
Track.Length = length
Track.Count = COUNT
Track.Shortcut = short
Track.ShortcutLength = shortLength

local function wrapIndex(i)
	return (i - 1) % COUNT + 1
end
Track.wrapIndex = wrapIndex

-- Nearest point of the main loop. `hint` limits the search to nearby samples.
-- Returns s, lateral offset (right is positive), sample index, height, direction x, direction z
local function projectMain(x, z, hint, window)
	local best, bi, bt = math.huge, 1, 0
	local from, to = 1, COUNT
	if hint then
		from, to = hint - window, hint + window
	end
	for k = from, to do
		local i = (k - 1) % COUNT + 1
		local p = main[i]
		local dx, dz = x - p.x, z - p.z
		local t = dx * p.tx + dz * p.tz
		if t < 0 then
			t = 0
		elseif t > p.len then
			t = p.len
		end
		local ex, ez = dx - p.tx * t, dz - p.tz * t
		local d = ex * ex + ez * ez
		if d < best then
			best, bi, bt = d, i, t
		end
	end
	local p = main[bi]
	local dx, dz = x - p.x, z - p.z
	local side = -dx * p.tz + dz * p.tx
	local lat = math.sqrt(best)
	if side < 0 then
		lat = -lat
	end
	local q = main[bi % COUNT + 1]
	return p.s + bt, lat, bi, p.y + (q.y - p.y) * bt / p.len, p.tx, p.tz
end
Track.projectMain = projectMain

local function projectShort(x, z)
	local best, bi, bt = math.huge, 1, 0
	for i = 1, #short - 1 do
		local p = short[i]
		local dx, dz = x - p.x, z - p.z
		local t = dx * p.tx + dz * p.tz
		if t < 0 then
			t = 0
		elseif t > p.len then
			t = p.len
		end
		local ex, ez = dx - p.tx * t, dz - p.tz * t
		local d = ex * ex + ez * ez
		if d < best then
			best, bi, bt = d, i, t
		end
	end
	local p = short[bi]
	local side = -(x - p.x) * p.tz + (z - p.z) * p.tx
	local lat = math.sqrt(best)
	if side < 0 then
		lat = -lat
	end
	return p.s + bt, lat, bi, p.tx, p.tz
end
Track.projectShort = projectShort

-- where the shortcut leaves and rejoins the main road
Track.ShortFrom = (projectMain(short[1].x, short[1].z))
Track.ShortTo = (projectMain(short[#short].x, short[#short].z))
local SHORT_FROM, SHORT_TO = Track.ShortFrom, Track.ShortTo
local SHORT_SCALE = (SHORT_TO - SHORT_FROM) / shortLength
local SHORT_Y = main[wrapIndex(1)].y

function Track.sampleAt(s)
	s %= length
	local i = math.clamp(math.floor(s / length * COUNT) + 1, 1, COUNT)
	while main[i].s > s do
		i -= 1
	end
	while i < COUNT and main[i + 1].s <= s do
		i += 1
	end
	return i, s - main[i].s
end

-- the dry river gap and its ramp
do
	local from, to
	for i, p in main do
		if p.x < -600 * SCALE then
			if not from and p.tz > 0 and p.z >= GAP_FROM_Z then
				from = i
			end
			if from and not to and p.z >= GAP_TO_Z then
				to = i
			end
		end
	end
	Track.GapFrom, Track.GapTo = main[from].s, main[to].s
	for i = 1, COUNT do
		local p = main[i]
		p.base = p.y -- ground level without the ramp, used by the landscape
		local d = Track.GapFrom - p.s
		if d >= 0 and d < RAMP_LENGTH then
			local t = 1 - d / RAMP_LENGTH
			p.y += RAMP_RISE * t * t
		end
		p.gap = p.s >= Track.GapFrom and p.s < Track.GapTo
	end
	SHORT_Y = main[Track.sampleAt(SHORT_FROM)].y
end
Track.ShortcutHeight = SHORT_Y
Track.RiverBed = -22
Track.PadFrom, Track.PadTo = Track.GapFrom - 165, Track.GapFrom - 2

-- Finds which road a point belongs to.
-- Returns onShortcut, s (always main-loop distance), lateral, half width, height, direction x, direction z, index
function Track.locate(x, z, hint)
	local s, lat, index, y, tx, tz = projectMain(x, z, hint, 10)
	local over = math.abs(lat) - HALF
	if over <= 0 or s < SHORT_FROM - 60 or s > SHORT_TO + 60 then
		return false, s, lat, HALF, y, tx, tz, index
	end
	local ss, slat, _, stx, stz = projectShort(x, z)
	if math.abs(slat) - SHORT_HALF < over then
		local mapped = SHORT_FROM + ss * SHORT_SCALE
		return true, mapped, slat, SHORT_HALF, SHORT_Y, stx, stz, (Track.sampleAt(mapped))
	end
	return false, s, lat, HALF, y, tx, tz, index
end

-- World position on the main road.
function Track.point(s, lat)
	local i, t = Track.sampleAt(s)
	local p, q = main[i], main[i % COUNT + 1]
	lat = lat or 0
	return p.x + p.tx * t - p.tz * lat, p.y + (q.y - p.y) * t / p.len, p.z + p.tz * t + p.tx * lat, p.tx, p.tz
end

function Track.shortPoint(ss, lat)
	ss = math.clamp(ss, 0, shortLength)
	local i = math.clamp(math.floor(ss / shortLength * (#short - 1)) + 1, 1, #short - 1)
	while i > 1 and short[i].s > ss do
		i -= 1
	end
	while i < #short - 1 and short[i + 1].s <= ss do
		i += 1
	end
	local p, t = short[i], ss - short[i].s
	lat = lat or 0
	return p.x + p.tx * t - p.tz * lat, SHORT_Y, p.z + p.tz * t + p.tx * lat, p.tx, p.tz
end

function Track.shortToMain(ss)
	return SHORT_FROM + ss * SHORT_SCALE
end
function Track.mainToShort(s)
	return (s - SHORT_FROM) / SHORT_SCALE
end

-- signed bend (radians per stud) averaged over a stretch ahead; right turns are positive
function Track.curvature(s, span)
	local i = Track.sampleAt(s)
	local j = Track.sampleAt(s + span)
	local a, b = main[i], main[j]
	return math.asin(math.clamp(a.tx * b.tz - a.tz * b.tx, -1, 1)) / span
end

function Track.wrapDelta(delta)
	return (delta + length / 2) % length - length / 2
end

-- landmark positions used by the world builder, bots and tests
Track.Sections = {
	{ Name = "Start", From = length - 230, To = length + 330 },
	{ Name = "Arch bend", From = 700, To = 1500 },
	{ Name = "Aircraft", From = 0, To = 0 },
	{ Name = "Crusher alley", From = SHORT_FROM, To = SHORT_TO },
	{ Name = "River jump", From = Track.GapFrom - 200, To = Track.GapTo + 200 },
}
do
	-- the aircraft sits on the straight that leads to crusher alley
	local from = projectMain(335 * SCALE, -108 * SCALE)
	local to = projectMain(60 * SCALE, -140 * SCALE)
	Track.PlaneFrom, Track.PlaneTo = from, to
	Track.Sections[3].From, Track.Sections[3].To = from - 60, to + 60
	Track.ArchAt = (projectMain(928 * SCALE, 370 * SCALE))
	Track.Sections[2].From, Track.Sections[2].To = Track.ArchAt - 480, Track.ArchAt + 420
end

-- distances along the shortcut where crushers stand
Track.Crushers = { shortLength * 0.32, shortLength * 0.5, shortLength * 0.68 }

function Track.checkpointAt(k)
	return (k - 1) * length / Config.Match.Checkpoints
end

-- starting grid: two staggered rows of four behind the line
function Track.grid(slot)
	local row = math.floor((slot - 1) / 4)
	local col = (slot - 1) % 4
	return -(22 + row * 26 + col * 5), -16.5 + col * 11
end

-- scrap spots along the loop: groups placed by hand-tuned rhythm, not even spacing
do
	local spots = {}
	local groups = {
		{ 0.035, -13, 0, 13 }, { 0.085, 10 }, { 0.125, -15, -6 }, { 0.175, 6, 15 }, { 0.235, -8, 0, 8 },
		{ 0.29, 14 }, { 0.335, -14, -4 }, { 0.385, 0, 12 }, { 0.425, -10 }, { 0.475, -14, 0, 14 },
		{ 0.56, 8, 16 }, { 0.605, -12, -2 }, { 0.665, 12 }, { 0.70, -14, 0, 14 }, { 0.795, -12, 12 },
		{ 0.835, 4 }, { 0.875, -14, -5 }, { 0.915, 8, 16 }, { 0.955, -8, 8 },
	}
	for _, group in groups do
		for i = 2, #group do
			local s = group[1] * length + (i % 2) * 7
			local x, y, z = Track.point(s, group[i])
			table.insert(spots, { x = x, y = y, z = z, s = s, lat = group[i] })
		end
	end
	for i, f in { 0.23, 0.41, 0.59, 0.8 } do
		local x, y, z = Track.shortPoint(shortLength * f, i % 2 == 0 and 5 or -5)
		table.insert(spots, { x = x, y = y, z = z, s = Track.shortToMain(shortLength * f), lat = 0, short = true })
	end
	Track.Spots = spots
end

return Track
