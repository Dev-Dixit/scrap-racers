-- The big set pieces: start line, garage, crashed aircraft, rock arch, crusher alley and river jump.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Kit = require(Shared.Kit)
local Layout = require(Shared.Layout)
local Track = require(Shared.Track)
local Landscape = require(script.Parent.Landscape)
local Props = require(script.Parent.Props)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos = math.pi, math.sin, math.cos

local Landmarks = {}

-- frame on the road at distance s, looking along the race direction
local function onRoad(s, lat)
	local x, y, z, tx, tz = Track.point(s, lat or 0)
	return CFrame.lookAt(V(x, y, z), V(x + tx, y, z + tz))
end
Landmarks.onRoad = onRoad

local function bulbs(k, from, to, count, color)
	for i = 0, count do
		local p = from:Lerp(to, i / count)
		k:ball(CF(p + V(0, -sin(i / count * pi) * 4, 0)), 0.9, color, M.Neon)
	end
end

function Landmarks.start(kit)
	local k = kit:group("StartLine", onRoad(0))
	for i = 0, 15 do
		for j = 0, 2 do
			k:box(CF(-22.5 + i * 3, 0.06, j * 3 - 3), V(3, 0.08, 3), (i + j) % 2 == 0 and C.Bone or C.DarkSteel, M.Concrete)
		end
	end
	-- gantry made from two crane towers and a container
	for s = -1, 1, 2 do
		for y = 0, 3 do
			for sx = -1, 1, 2 do
				for sz = -1, 1, 2 do
					k:box(CF(s * 31 + sx * 2, y * 8 + 3, sz * 2), V(0.8, 9, 0.8), C.Yellow, M.CorrodedMetal)
				end
			end
			k:beam(V(s * 31 - 2, y * 8, -2), V(s * 31 + 2, y * 8 + 8, -2), 0.5, C.Yellow, M.CorrodedMetal)
			k:beam(V(s * 31 - 2, y * 8, 2), V(s * 31 + 2, y * 8 + 8, 2), 0.5, C.Yellow, M.CorrodedMetal)
		end
		k:cyl(CF(s * 31, 34, 0) * A(pi / 2, 0, 0), 2, 9, C.Rubber, M.Rubber)
		k:cyl(CF(s * 31, 34, 0) * A(pi / 2, 0, 0), 2.3, 5, C.Rust, M.CorrodedMetal)
	end
	k:box(CF(0, 32, 0), V(58, 10, 3), C.DarkRust, M.CorrodedMetal)
	for _, z in { -1.7, 1.7 } do
		local sign = k:box(CF(0, 32, z), V(52, 8, 0.4), C.Teal, M.Metal)
		k:text(sign, z < 0 and Enum.NormalId.Front or Enum.NormalId.Back, "SCRAP RACERS", C.Bone)
	end
	for i = 0, 18 do
		k:ball(CF(-27 + i * 3, 37.4, 1.7), 1, i % 2 == 0 and C.Lamp or C.Hot, M.Neon)
		k:ball(CF(-27 + i * 3, 37.4, -1.7), 1, i % 2 == 0 and C.Lamp or C.Hot, M.Neon)
	end
	-- grid boxes
	for slot = 1, Config.Match.MaxCars do
		local s, lat = Track.grid(slot)
		local g = kit:group("GridSlot", onRoad(s - 6, lat))
		g:box(CF(0, 0.06, -12), V(8, 0.08, 0.6), C.Bone, M.Concrete)
		g:box(CF(-4, 0.06, -9), V(0.6, 0.08, 6), C.Bone, M.Concrete)
		g:box(CF(4, 0.06, -9), V(0.6, 0.08, 6), C.Bone, M.Concrete)
	end
	-- grandstands full of junkyard fans
	local rng = Random.new(5)
	for _, at in { 70, -90, -190 } do
		local g = kit:group("Grandstand", onRoad(at, 40) * A(0, -pi / 2, 0) * A(0, pi, 0))
		for row = 0, 4 do
			g:box(CF(0, 1.5 + row * 2.4, row * 3.6), V(56, 3 + row * 4.8, 3.6), C.OldWood, M.WoodPlanks)
			for i = 1, 11 do
				if rng:NextNumber() < 0.72 then
					local x = -28 + i * 4.7 + rng:NextNumber(-1, 1)
					local y = 3 + row * 4.8
					local shirt = ({ C.Red, C.Teal, C.Yellow, C.Bone, C.Rust })[rng:NextInteger(1, 5)]
					g:box(CF(x, y + 1.2, row * 3.6), V(1.8, 2.4, 1), shirt, M.Fabric)
					g:ball(CF(x, y + 3, row * 3.6), 1.4, Color3.fromRGB(198, 144, 104), M.SmoothPlastic)
				end
			end
		end
		for sx = -1, 1, 2 do
			g:box(CF(sx * 27, 17, 14), V(1, 36, 1), C.DarkRust, M.CorrodedMetal)
			g:box(CF(sx * 27, 15, -1), V(0.8, 32, 0.8), C.DarkRust, M.CorrodedMetal)
		end
		g:box(CF(0, 33, 7) * A(-0.12, 0, 0), V(60, 0.6, 22), C.Rust, M.CorrodedMetal)
		bulbs(g, V(-27, 31, -3), V(27, 31, -3), 14, C.Lamp)
	end
end

-- The camera in the menu looks into this open shed.
function Landmarks.garage(kit)
	local G = Layout.Garage
	local k = kit:group("Garage", CF(G.x, G.y - 0.8, G.z) * A(0, G.yaw, 0))
	-- dark, matt surfaces: the camera is close and the lamps are near
	k:box(CF(0, 0, 4), V(54, 1.6, 44), Color3.fromRGB(104, 96, 90), M.Concrete)
	k:cyl(CF(0, 1, 0), 0.6, 19, C.DarkSteel, M.DiamondPlate)
	k:cyl(CF(0, 0.95, 0), 0.5, 20, Color3.fromRGB(150, 84, 34), M.Neon)
	for i = 0, 9 do -- patchwork back wall
		local x = -24.3 + i * 5.4
		local color = ({ C.DarkRust, C.Teal:Lerp(C.DarkSteel, 0.4), C.Rust:Lerp(C.DarkSteel, 0.35), C.DarkSteel:Lerp(C.Steel, 0.3), C.Wood })[i % 5 + 1]
		k:box(CF(x, 11, 25), V(5.4, 21 + (i * 7) % 3, 0.8), color, i % 5 == 4 and M.WoodPlanks or M.CorrodedMetal)
	end
	for sx = -1, 1, 2 do
		for i = 0, 3 do
			k:box(CF(sx * 27, 11, 21.5 - i * 7), V(0.8, 21, 7), i % 2 == 0 and C.DarkRust or C.Teal, M.CorrodedMetal)
		end
		for _, z in { -16, 0, 24 } do
			k:box(CF(sx * 26, 11.5, z), V(1.6, 23, 1.6), C.DarkSteel, M.Metal)
		end
	end
	for z = -16, 24, 10 do
		k:box(CF(0, 22.6, z), V(54, 1.4, 1.2), C.DarkSteel, M.Metal)
	end
	for i = 0, 5 do
		k:box(CF(-22.5 + i * 9, 23.8, 5), V(9, 0.5, 44), i % 2 == 0 and C.Rust or C.PaleRust, M.CorrodedMetal)
	end
	local sign = k:box(CF(0, 27.5, -16.5), V(34, 6, 0.6), C.DarkRust, M.CorrodedMetal)
	k:text(sign, Enum.NormalId.Front, "THE CHOP SHOP", C.Lamp)
	bulbs(k, V(-26, 22, -17), V(26, 22, -17), 12, C.Lamp)
	for _, x in { -13, 13 } do
		k:pipe(V(x, 22, 2), V(x, 17, 2), 0.2, C.DarkSteel, M.Metal)
		k:cyl(CF(x, 16.6, 2), 1, 4, C.Teal, M.Metal)
		local lamp = Config.Look.GarageLamp
		k:light(k:cyl(CF(x, 16, 2), 0.3, 3.2, C.Lamp, M.Neon), Color3.fromRGB(255, 232, 206), lamp.Range, lamp.Brightness)
	end
	-- workbench, tools, tyres, barrels, chain hoist
	k:box(CF(-13, 4.4, 21.5), V(20, 0.8, 5), C.Wood, M.WoodPlanks)
	for _, x in { -22, -4 } do
		k:box(CF(x, 2.4, 21.5), V(1, 4, 4), C.Wood, M.Wood)
	end
	k:box(CF(-13, 11, 24.3), V(18, 8, 0.4), C.OldWood, M.WoodPlanks)
	for i = 0, 6 do
		k:box(CF(-20 + i * 2.4, 11 + i % 2, 24), V(0.5, 3 + i % 3, 0.3), C.Steel, M.Metal)
	end
	k:box(CF(-17, 5.8, 21), V(3.4, 2, 2.4), C.Red, M.Metal)
	k:box(CF(-9, 5.6, 21), V(2, 1.6, 2), C.Yellow, M.Metal)
	k:box(CF(10, 4.3, 22), V(8, 7, 4), C.Red, M.Metal)
	for i = 0, 3 do
		k:box(CF(10, 1.9 + i * 1.7, 19.9), V(7, 1.3, 0.3), C.DarkRust, M.Metal)
	end
	local rng = Random.new(11)
	Props.tyres(k:group("Tyres", CF(20, 0.8, 16)), rng)
	Props.barrels(k:group("Barrels", CF(-21, 0.8, 8)), rng)
	k:pipe(V(15, 22, 12), V(15, 12, 12), 0.3, C.Steel, M.Metal)
	k:box(CF(15, 10.6, 12), V(4, 3, 3), C.DarkSteel, M.DiamondPlate)
end

-- A cargo plane that came down across the track. The road runs through its broken belly.
function Landmarks.aircraft(kit)
	local from, to = Track.PlaneFrom, Track.PlaneTo
	local radius, panels = 35, 12
	local rings = math.floor((to - from) / 13)
	local rng = Random.new(77)
	local k = kit:group("Aircraft")
	for i = 0, rings do
		local g = k:group("Ring", onRoad(from + i * 13) * CF(0, 3, 0))
		local torn = i < 2 or i > rings - 2 or math.abs(i - rings * 0.55) < 1.2
		for p = 0, panels do
			local a = -0.12 + (pi + 0.24) * p / panels
			local at = A(0, 0, a) * CF(radius, 0, 0)
			g:box(at * CF(-0.9, 0, 0), V(1.6, radius * pi / panels + 0.6, 1.2), C.DarkSteel, M.Metal) -- ribs
			local skin = not (torn and rng:NextNumber() < 0.6) and rng:NextNumber() > 0.1
			if skin then
				local stripe = p == 3 or p == panels - 3
				local window = (p == 2 or p == panels - 2) and i % 2 == 0
				g:box(at * CF(0.3, 0, -6.5), V(0.7, radius * pi / panels + 0.5, 13.4),
					stripe and C.Red or (p + i) % 5 == 0 and C.PaleRust or C.Bone, M.Metal)
				if window then
					g:box(at * CF(0, 0, -6.5), V(1.6, 3.4, 4), C.Cool, M.Glass)
				end
			end
		end
		if i % 4 == 2 then
			g:light(g:box(CF(0, radius - 2.4, 0), V(5, 0.4, 1.4), C.Lamp, M.Neon), C.Lamp, 50, 1.6)
		end
	end
	-- wings lie where they fell
	local mid = (from + to) / 2
	for side = -1, 1, 2 do
		local w = k:group("Wing", onRoad(mid + 30, side * 72) * CF(0, 3, 0) * A(0.03, side * 0.35, side * 0.12))
		w:box(CF(0, 2, 0), V(66, 2.6, 26), C.Bone, M.Metal)
		w:wedge(CF(0, 2, -16) * A(0, pi, 0), V(66, 2.6, 6), C.PaleRust, M.Metal)
		w:box(CF(side * 25, 3.4, 0), V(5, 0.3, 26), C.Red, M.Metal)
		for e = -1, 1, 2 do
			w:cyl(CF(e * 15, 1.5, -17) * A(pi / 2, 0, 0), 17, 8.5, C.Steel, M.CorrodedMetal)
			w:cyl(CF(e * 15, 1.5, -25.6) * A(pi / 2, 0, 0), 0.6, 7, C.Rubber, M.Metal)
			for b = 0, 2 do
				w:box(CF(e * 15, 1.5, -26.4) * A(0, 0, b * 2 * pi / 3 + e) * CF(0, 5, 0), V(1.4, 10, 0.4), C.DarkSteel, M.Metal)
			end
		end
	end
	-- the tail stands over the way in, the cockpit beside the way out
	local t = k:group("Tail", onRoad(from - 6) * CF(0, 36, 0))
	t:box(CF(0, 17, 4) * A(-0.3, 0, 0), V(2.4, 32, 18), C.Bone, M.Metal)
	t:box(CF(0, 26, 6) * A(-0.3, 0, 0), V(2.7, 8, 18), C.Red, M.Metal)
	t:box(CF(0, 4, 4), V(58, 1.8, 13), C.Bone, M.Metal)
	local n = k:group("Cockpit", onRoad(to + 34, -62) * CF(0, 9, 0) * A(0.16, 0.7, 0.2))
	n:ball(CF(0, 0, -10), 27, C.Bone, M.Metal)
	n:cyl(CF(0, 0, 2) * A(pi / 2, 0, 0), 24, 27, C.Bone, M.Metal)
	n:cyl(CF(0, 0, 8) * A(pi / 2, 0, 0), 3, 27.4, C.Red, M.Metal)
	for i = -2, 2 do
		n:box(A(0, i * 0.36, 0) * CF(0, 6, -22) * A(0.5, 0, 0), V(4, 4, 1), C.DarkSteel, M.Glass)
	end
end

-- Rock arch over the big bend, moulded into the terrain.
function Landmarks.arch(terrain)
	local s = Track.ArchAt
	local function rib(at, span, height, thick)
		local frame = onRoad(at)
		for i = 0, 44 do
			local a = pi * i / 44
			local p = frame * V(cos(a) * span, sin(a) * height - 4, sin(i * 0.7) * 3)
			local r = thick * (1.15 - 0.4 * sin(a)) + sin(i * 1.9) * 1.6
			terrain:FillBall(p, r, math.floor(p.Y / 12) % 3 == 0 and M.Rock or M.Sandstone)
		end
	end
	rib(s, 74, 82, 23)
	rib(s + 20, 76, 76, 20)
	rib(s + 330, 70, 66, 15)
end

function Landmarks.crusherAlley(kit)
	local half = Config.Track.ShortcutHalfWidth
	local rng = Random.new(21)
	local function at(ss, lat)
		local x, y, z, tx, tz = Track.shortPoint(ss, lat)
		return CFrame.lookAt(V(x, y, z), V(x + tx, y, z + tz))
	end
	local colors = { C.Rust, C.Teal, C.PaleRust, C.FadedTeal, C.Red, C.DarkRust }
	-- container canyon on both sides, away from the main road
	for ss = 20, Track.ShortcutLength - 20, 27 do
		for side = -1, 1, 2 do
			local f = at(ss, side * (half + 7))
			local clear = true
			for e = -1, 1 do
				local p = f * V(0, 0, e * 13)
				local _, lat = Track.projectMain(p.X, p.Z)
				clear = clear and math.abs(lat) > Config.Track.HalfWidth + 8
			end
			if clear then
				local k = kit:group("AlleyWall", f * A(0, pi / 2, 0) * CF(0, -0.6, 0))
				for level = 0, rng:NextInteger(1, 2) do
					Props.container(k, CF(rng:NextNumber(-1, 1), level * 9, 0), colors[rng:NextInteger(1, #colors)])
				end
			end
		end
	end
	-- frames; the moving blocks are drawn by each player's own machine from the race clock
	for i, ss in Track.Crushers do
		local k = kit:group("Crusher" .. i, at(ss))
		local len = Config.Crushers.HalfLength
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				k:box(CF(sx * (half + 2), 26, sz * (len + 2)), V(3, 54, 3), C.Yellow, M.CorrodedMetal)
				for b = 0, 3 do
					k:box(CF(sx * (half + 2), 4 + b * 7, sz * (len + 2)) * A(0, 0, 0.6), V(3.4, 1.6, 3.3), C.DarkSteel, M.Metal)
				end
			end
			k:box(CF(sx * (half + 2), 52, 0), V(4, 4, len * 2 + 8), C.DarkRust, M.CorrodedMetal)
		end
		k:box(CF(0, 53, 0), V(half * 2 + 8, 5, 10), C.DarkRust, M.CorrodedMetal)
		for _, x in { -8, 8 } do
			k:cyl(CF(x, 50, 0), 9, 5, C.Steel, M.Metal)
		end
		for s = 0, 9 do -- hazard stripes on the floor
			for _, z in { -len, len } do
				k:box(CF(-half + 1.5 + s * 3, 0.06, z), V(3, 0.1, 2.4), s % 2 == 0 and C.Yellow or C.DarkSteel, M.Concrete)
			end
		end
	end
	local s = kit:group("AlleySign", onRoad(Track.ShortFrom - 40, 36))
	s:box(CF(0, 9, 0), V(1, 20, 1), C.DarkRust, M.CorrodedMetal)
	local board = s:box(CF(-1, 20, 1), V(19, 8, 0.7), C.Yellow, M.Metal)
	s:text(board, Enum.NormalId.Back, "SHORTCUT*", C.DarkSteel)
	local small = s:box(CF(-1, 14.4, 1), V(15, 2.6, 0.6), C.Bone, M.Metal)
	s:text(small, Enum.NormalId.Back, "*may be crushing", C.Red)
	Props.crane(kit:group("Crane", at(Track.ShortcutLength * 0.42, -half - 36) * CF(0, -2, 0) * A(0, -pi / 2, 0)), rng)
end

function Landmarks.riverJump(kit)
	local from, to = Track.GapFrom, Track.GapTo
	local k = kit:group("Ramp")
	for d = 4, 96, 13 do -- trestles
		local f = onRoad(from - d)
		local g = k:group("Trestle", f)
		local drop = f.Y - Landscape.ground(f.X, f.Z) + 2
		if drop > 4 then
			for x = -20, 20, 10 do
				g:box(CF(x, -drop / 2 - 1, 0), V(1.4, drop, 1.4), C.Wood, M.Wood)
			end
			g:beam(V(-20, -2, 0), V(20, -drop, 0), 0.8, C.OldWood, M.Wood)
		end
	end
	for side = -1, 1, 2 do
		local g = kit:group("JumpGate", onRoad(from - 14, side * 29))
		g:box(CF(0, 6, 0), V(2, 52, 2), C.DarkRust, M.CorrodedMetal)
		for i = 0, 5 do
			g:box(CF(0, 6 + i * 4, 1.2) * A(0, 0, side * 0.6), V(5, 1, 0.4), i % 2 == 0 and C.Hot or C.Lamp, M.Neon)
		end
		g:light(g:ball(CF(0, 33, 0), 3, C.Hot, M.Neon), C.Hot, 50, 2)
	end
	local b = kit:group("JumpBanner", onRoad(from - 14))
	b:box(CF(0, 32, 0), V(58, 1.6, 1.6), C.DarkRust, M.CorrodedMetal)
	local sign = b:box(CF(0, 36, 0.5), V(36, 7, 0.6), C.Red, M.Metal)
	b:text(sign, Enum.NormalId.Back, "DON'T LIFT!", C.Bone)
	-- a few who lifted
	local rng = Random.new(3)
	for i, x in { -30, 14, 46 } do
		local px, _, pz = Track.point((from + to) / 2, x)
		Props.wreck(kit:group("RiverWreck", CF(px, Track.RiverBed - 0.5, pz) * A(0, i * 2, 0)), rng)
	end
end

return Landmarks
