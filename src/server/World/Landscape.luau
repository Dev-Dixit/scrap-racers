--!native
--!optimize 2
-- The canyon as one pure function: height(x, z). The terrain is written from it and every prop stands on it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Track = require(Shared.Track)
local Layout = require(Shared.Layout)

local W = Config.World
local SEED = W.Seed * 0.137
local CELL = 16
local CLIFF_DEPTH = 80
local SHELL = W.CliffStart + CLIFF_DEPTH + 70 -- nobody can see the plateau further in than this
local MARGIN = SHELL + 40
local River = Layout.River
local noise, clamp, floor, abs, max, min, sqrt =
	math.noise, math.clamp, math.floor, math.abs, math.max, math.min, math.sqrt

local Landscape = {}

local function smooth(t)
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
Landscape.smooth = smooth

local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
for _, p in Track.Main do
	minX, maxX = min(minX, p.x), max(maxX, p.x)
	minZ, maxZ = min(minZ, p.z), max(maxZ, p.z)
end
minX, minZ = floor((minX - MARGIN) / 64) * 64, floor((minZ - MARGIN) / 64) * 64
maxX, maxZ = math.ceil((maxX + MARGIN) / 64) * 64, math.ceil((maxZ + MARGIN) / 64) * 64
Landscape.Bounds = { minX = minX, maxX = maxX, minZ = minZ, maxZ = maxZ }

-- Lonely rock towers on the skyline: x, z, radius, height
local BUTTES = {
	{ 120, 330, 120, 330 },
	{ -330, 520, 95, 290 },
	{ 520, 470, 85, 260 },
	{ -420, 130, 80, 250 },
}

-- Coarse grids: distance to the nearest road edge, and the road height around there.
local NX, NZ = (maxX - minX) / CELL + 1, (maxZ - minZ) / CELL + 1
local edgeGrid, baseGrid = table.create(NX * NZ, 0), table.create(NX * NZ, 0)
do
	local px, pz, py, ph = {}, {}, {}, {}
	for _, p in Track.Main do
		table.insert(px, p.x)
		table.insert(pz, p.z)
		table.insert(py, p.base)
		table.insert(ph, Config.Track.HalfWidth)
	end
	for _, p in Track.Shortcut do
		table.insert(px, p.x)
		table.insert(pz, p.z)
		table.insert(py, Track.ShortcutHeight)
		table.insert(ph, Config.Track.ShortcutHalfWidth)
	end
	for iz = 0, NZ - 1 do
		local z = minZ + iz * CELL
		for ix = 0, NX - 1 do
			local x = minX + ix * CELL
			local best, sum, weight = math.huge, 0, 0
			for k = 1, #px do
				local dx, dz = x - px[k], z - pz[k]
				local d2 = dx * dx + dz * dz
				local edge = sqrt(d2) - ph[k]
				if edge < best then
					best = edge
				end
				local w = 1 / (d2 + 30)
				w *= w
				sum += py[k] * w
				weight += w
			end
			local at = iz * NX + ix + 1
			edgeGrid[at], baseGrid[at] = best, sum / weight
		end
	end
end

local function grids(x, z)
	local fx, fz = clamp((x - minX) / CELL, 0, NX - 1.001), clamp((z - minZ) / CELL, 0, NZ - 1.001)
	local ix, iz = floor(fx), floor(fz)
	fx -= ix
	fz -= iz
	local a = iz * NX + ix + 1
	local c = a + NX
	local w00, w10, w01, w11 = (1 - fx) * (1 - fz), fx * (1 - fz), (1 - fx) * fz, fx * fz
	return edgeGrid[a] * w00 + edgeGrid[a + 1] * w10 + edgeGrid[c] * w01 + edgeGrid[c + 1] * w11,
		baseGrid[a] * w00 + baseGrid[a + 1] * w10 + baseGrid[c] * w01 + baseGrid[c + 1] * w11
end

-- distance from the nearest road edge (negative on the road)
function Landscape.edge(x, z)
	return (grids(x, z))
end

-- 1 inside the river gorge, 0 on dry land
local function riverCut(x, z)
	local wobble = noise(x / 60, SEED, 3) * 14 * smooth(abs(x + 955) / 90 - 0.5) -- straight where the road jumps
	local across = 1 - smooth((abs(z - River.z + wobble) - River.half + 12) / 12)
	return across * smooth((x - River.west) / 50) * smooth((River.east - x) / 50)
end
Landscape.riverCut = riverCut

local G = Layout.Garage

-- Returns height, distance from the road edge, and how much of a cliff this is (0..1).
-- Height is nil where the plateau is out of everybody's sight.
function Landscape.height(x: number, z: number): (number?, number, number)
	local edge, base = grids(x, z)
	local yard = smooth((sqrt((x - G.x) ^ 2 + (z - G.z) ^ 2) - 48) / 45) -- level ground around the garage

	-- under the road, then a flat verge, then gentle dunes
	local out = clamp(edge, 0, 200)
	local dunes = noise(x / 74, z / 74, SEED) * 9 + noise(x / 27, z / 27, SEED + 9) * 2.5
	local h = base - 3 + 2.2 * smooth((edge - 1) / 6) + (dunes + 2 + out * 0.05) * smooth((edge - 10) / 45) * yard

	-- cliffs: ledges and steep steps, cut by gullies
	local rough = noise(x / 52, z / 52, SEED + 20) * 30 + noise(x / 19, z / 19, SEED + 31) * 9
	local start = W.CliffStart + noise(x / 210, z / 210, SEED + 40) * 50 + (1 - yard) * 45
	local t = clamp((edge + rough - start) / CLIFF_DEPTH, 0, 1)
	if t > 0 then
		local top = W.CliffHeight * clamp(0.68 + noise(x / 300, z / 300, SEED + 55) * 0.95, 0.4, 1)
		local steps = t * 3
		local k = min(floor(steps), 2)
		h += (k + smooth((steps - k - 0.3) / 0.45)) / 3 * top + noise(x / 33, z / 33, SEED + 70) * 7 * t
	end

	local tower = false
	for _, b in BUTTES do
		local d = sqrt((x - b[1]) ^ 2 + (z - b[2]) ^ 2) + rough * 0.8
		if d < b[3] + 30 then
			tower = true
			local u = 1 - d / b[3]
			h = max(h, base + b[4] * (0.45 * smooth(u * 4) + 0.55 * smooth((u - 0.3) * 6)))
		end
	end

	local cut = riverCut(x, z)
	if cut > 0 then
		h += (Track.RiverBed - 1.5 + noise(x / 20, z / 20, SEED) * 2 - h) * cut
	end
	if edge > SHELL and not tower and cut == 0 then
		return nil, edge, 1 :: number
	end
	return h, edge, t
end

-- ground height for props, never nil
function Landscape.ground(x: number, z: number): number
	return (Landscape.height(x, z)) or Config.World.CliffHeight
end

local M = Enum.Material
local BANDS = { M.Sandstone, M.Rock, M.Sandstone, M.Limestone, M.Rock, M.Sandstone, M.Rock }

local function materialAt(x, y, z, top, cliff, cut)
	if cut > 0.9 then
		return M.Mud
	end
	if (cliff > 0.03 or top - y > 6) and top - y > 1.5 or cliff > 0.99 then
		local band = floor((y + noise(x / 90, z / 90, SEED + 80) * 16) / 13)
		return BANDS[band % #BANDS + 1]
	end
	if noise(x / 48, z / 48, SEED + 90) > 0.22 then
		return M.Ground
	end
	return M.Sand
end

Landscape.Colors = {
	[M.Sand] = Color3.fromRGB(214, 150, 100),
	[M.Ground] = Color3.fromRGB(176, 112, 74),
	[M.Sandstone] = Color3.fromRGB(196, 104, 62),
	[M.Rock] = Color3.fromRGB(142, 66, 46),
	[M.Limestone] = Color3.fromRGB(222, 164, 118),
	[M.Mud] = Color3.fromRGB(150, 100, 72),
}

-- Writes the terrain in 64-stud tiles. `rest` is called often so the server can breathe.
function Landscape.write(terrain, rest)
	for material, color in Landscape.Colors do
		terrain:SetMaterialColor(material, color)
	end
	local V = W.Voxel
	local N = 64 / V
	for z0 = minZ, maxZ - 64, 64 do
		for x0 = minX, maxX - 64, 64 do
			local heights, low: number, high: number, any = {}, math.huge, -math.huge, false
			-- one extra column all round, so neighbouring tiles never leave a slit
			for i = 0, N + 1 do
				local row = {}
				for k = 0, N + 1 do
					local h = (Landscape.height(x0 + (i - 0.5) * V, z0 + (k - 0.5) * V))
					row[k] = h or false
					if h then
						low, high, any = min(low, h), max(high, h), true
					end
				end
				heights[i] = row
			end
			if any then
				local y0 = floor((low - 8) / V) * V
				local y1 = math.ceil((high + 4) / V) * V
				local NY = (y1 - y0) / V
				local materials, fill = table.create(N), table.create(N)
				for i = 1, N do
					local mx, fx = table.create(NY), table.create(NY)
					for j = 1, NY do
						mx[j], fx[j] = table.create(N, M.Air), table.create(N, 0)
					end
					local x = x0 + (i - 0.5) * V
					for k = 1, N do
						local h = heights[i][k]
						if h then
							local z = z0 + (k - 0.5) * V
							local cut = riverCut(x, z)
							local slope = max(
								abs((heights[i + 1][k] or h) - (heights[i - 1][k] or h)),
								abs((heights[i][k + 1] or h) - (heights[i][k - 1] or h))
							) / (2 * V)
							local cliff = slope > 0.9 and 1 or 0
							for j = 1, NY do
								local y = y0 + (j - 1) * V
								local f = (h - y) / V
								if f <= 0 then
									break
								end
								fx[j][k] = f < 1 and f or 1
								mx[j][k] = materialAt(x, y, z, h, cliff, cut)
							end
						end
					end
					materials[i], fill[i] = mx, fx
				end
				terrain:WriteVoxels(
					Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + 64, y1, z0 + 64)),
					V, materials, fill
				)
			end
			rest()
		end
	end
end

return Landscape
