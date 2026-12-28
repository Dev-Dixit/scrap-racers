-- Every piece of roadside junk. Each function builds one prop around the kit's origin:
-- y = 0 is the ground and -Z is the side that faces the road.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Kit)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos = math.pi, math.sin, math.cos

local Props = {}

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end
local PAINTS = { C.Rust, C.Teal, C.Yellow, C.Red, C.FadedTeal, C.PaleRust, C.Bone }

function Props.barrels(k, rng)
	for i = 1, rng:NextInteger(3, 6) do
		local a = i * 1.3 + rng:NextNumber() * 0.5
		local r = i == 1 and 0 or 3.2 + rng:NextNumber()
		local at = CF(cos(a) * r, 0, sin(a) * r)
		local color = pick(rng, PAINTS)
		if rng:NextNumber() < 0.25 then
			k:roll(at * CF(0, 1.2, 0) * A(0, a, 0), 3.6, 2.4, color, M.CorrodedMetal)
		else
			k:cyl(at * CF(0, 1.8, 0), 3.6, 2.4, color, M.CorrodedMetal)
			k:cyl(at * CF(0, 2.5, 0), 0.25, 2.6, C.DarkSteel, M.Metal)
		end
	end
	k:cyl(CF(0.3, 5.3, 0.2) * A(0.06, 0, 0), 3.4, 2.4, pick(rng, PAINTS), M.CorrodedMetal)
end

function Props.tyres(k, rng)
	for i = 1, rng:NextInteger(2, 4) do
		local x, z = (i - 2) * 3.6, rng:NextNumber(-1.5, 1.5)
		for j = 1, rng:NextInteger(2, 5) do
			local at = CF(x + rng:NextNumber(-0.25, 0.25), j * 1.2 - 0.6, z + rng:NextNumber(-0.25, 0.25))
			k:cyl(at, 1.15, 3.5, C.Rubber, M.Rubber)
			k:cyl(at, 1.18, 1.7, j % 2 == 0 and C.DarkRust or C.DarkSteel, M.CorrodedMetal)
		end
	end
	k:cyl(CF(4, 1.5, -3) * A(1.2, 0.4, 0), 1.15, 3.5, C.Rubber, M.Rubber)
end

function Props.cactus(k, rng)
	local h = rng:NextNumber(9, 15)
	k:cyl(CF(0, h / 2, 0), h, 2.3, C.Cactus, M.Grass)
	k:ball(CF(0, h, 0), 2.3, C.Cactus, M.Grass)
	for side = -1, 1, 2 do
		if rng:NextNumber() < 0.85 then
			local y, len, up = h * rng:NextNumber(0.35, 0.6), rng:NextNumber(2.4, 3.6), rng:NextNumber(2.5, 5)
			k:roll(CF(side * len / 2, y, 0), len, 1.5, C.Cactus, M.Grass)
			k:ball(CF(side * len, y, 0), 1.5, C.Cactus, M.Grass)
			k:cyl(CF(side * len, y + up / 2, 0), up, 1.5, C.Cactus, M.Grass)
			k:ball(CF(side * len, y + up, 0), 1.5, C.Cactus, M.Grass)
		end
	end
	if rng:NextNumber() < 0.4 then
		k:ball(CF(0, h + 1.3, 0), 0.9, C.Red, M.SmoothPlastic)
	end
end

function Props.rocks(k, rng)
	for i = 1, rng:NextInteger(3, 5) do
		local s = i == 1 and rng:NextNumber(6, 11) or rng:NextNumber(2, 5)
		local a, r = rng:NextNumber(0, 2 * pi), i == 1 and 0 or rng:NextNumber(5, 8)
		local turn = A(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, pi), rng:NextNumber(-0.4, 0.4))
		k:box(
			CF(cos(a) * r, s * 0.22, sin(a) * r) * turn,
			V(s, s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1)),
			i % 2 == 0 and C.RedRock or C.Sandstone, M.Slate
		)
	end
end

function Props.bush(k, rng)
	for i = 1, 6 do
		local a = i / 6 * 2 * pi + rng:NextNumber()
		k:box(
			CF(cos(a) * 0.9, 1.3, sin(a) * 0.9) * A(sin(a) * 0.7, 0, -cos(a) * 0.7),
			V(0.22, rng:NextNumber(3, 5), 0.22), C.DryBush, M.Wood
		)
	end
	k:ball(CF(0, 0.8, 0), 2.6, C.DryBush, M.Grass)
end

function Props.deadTree(k, rng)
	local h = rng:NextNumber(10, 15)
	local top = V(rng:NextNumber(-2, 2), h, rng:NextNumber(-2, 2))
	k:pipe(V(0, -1, 0), top, 1.4, C.OldWood, M.Wood)
	for i = 1, 5 do
		local from = top * (0.45 + i * 0.1)
		local a = i * 2.4 + rng:NextNumber()
		local to = from + V(cos(a) * 5, rng:NextNumber(2, 5), sin(a) * 5) * rng:NextNumber(0.6, 1)
		k:pipe(from, to, 0.6, C.OldWood, M.Wood)
		k:pipe(to, to + V(cos(a + 0.8) * 2, 1.8, sin(a + 0.8) * 2), 0.3, C.OldWood, M.Wood)
	end
end

-- A dead car: body, cabin frame, missing wheels.
local function carBody(k, at, color, rng)
	k:box(at * CF(0, 2, 0), V(6.4, 1.7, 14), color, M.CorrodedMetal)
	k:box(at * CF(0, 3.1, 4.6), V(6, 0.7, 4), color, M.CorrodedMetal)
	k:wedge(at * CF(0, 3.05, -4.8), V(6, 0.6, 4.2), color, M.CorrodedMetal)
	k:box(at * CF(0, 5.2, 0.6), V(5.4, 0.35, 5), color, M.CorrodedMetal)
	for sx = -1, 1, 2 do
		k:beam((at * CF(sx * 2.6, 2.8, -3.2)).Position, (at * CF(sx * 2.5, 5.1, -1.7)).Position, 0.4, C.DarkRust, M.CorrodedMetal)
		k:beam((at * CF(sx * 2.6, 2.8, 4)).Position, (at * CF(sx * 2.5, 5.1, 2.9)).Position, 0.4, C.DarkRust, M.CorrodedMetal)
		k:ball(at * CF(sx * 2.1, 2.2, -7), 1.2, rng:NextNumber() < 0.5 and C.Bone or C.DarkSteel, M.Glass)
		for sz = -1, 1, 2 do
			if rng:NextNumber() < 0.7 then
				k:roll(at * CF(sx * 3.1, 1.2, sz * 4.4), 1.1, 2.7, C.Rubber, M.Rubber)
			end
		end
	end
	k:box(at * CF(0, 2.3, 0.4), V(5.4, 2, 6.6), C.DarkSteel, M.Fabric)
	k:box(at * CF(0, 1.5, -7.1), V(6.6, 0.6, 0.5), C.Steel, M.Metal)
end

function Props.wreck(k, rng)
	local style = rng:NextNumber()
	local at = CF(0, -0.4, 0)
	if style < 0.25 then
		at = CF(0, 5.6, 0) * A(0, 0, pi + 0.1) -- on its roof
	elseif style < 0.45 then
		at = CF(0, 6.2, 0) * A(1.2, 0, 0) -- nose in the sand
	end
	carBody(k, at * A(0, rng:NextNumber(-0.6, 0.6), 0), pick(rng, PAINTS), rng)
end

function Props.wreckStack(k, rng)
	for i = 0, rng:NextInteger(2, 3) do
		local at = CF(rng:NextNumber(-0.6, 0.6), i * 4.4 - 0.4, 0) * A(0, pi / 2 + rng:NextNumber(-0.16, 0.16), 0)
		carBody(k, at, pick(rng, PAINTS), rng)
	end
end

function Props.scrapHeap(k, rng)
	local size = rng:NextNumber(10, 15)
	k:ball(CF(0, -size * 0.28, 0), size * 1.2, C.DarkRust, M.CorrodedMetal)
	for _ = 1, 15 do
		local a, r = rng:NextNumber(0, 2 * pi), rng:NextNumber(0, size * 0.72)
		local y = math.max(0.5, (1 - r / (size * 0.72)) * size * 0.4)
		local at = CF(cos(a) * r, y, sin(a) * r) * A(rng:NextNumber(-1, 1), a, rng:NextNumber(-1, 1))
		local kind = rng:NextInteger(1, 5)
		if kind == 1 then
			k:roll(at, 1.1, 3, C.Rubber, M.Rubber)
		elseif kind == 2 then
			k:cyl(at, rng:NextNumber(4, 9), 0.8, C.Steel, M.CorrodedMetal)
		elseif kind == 3 then
			k:box(at, V(5, 0.3, 4), pick(rng, PAINTS), M.CorrodedMetal)
		elseif kind == 4 then
			k:box(at, V(3, 2.4, 3), pick(rng, PAINTS), M.DiamondPlate)
		else
			k:box(at, V(0.8, 0.8, 9), C.PaleRust, M.CorrodedMetal)
		end
	end
end

local function container(k, at, color)
	k:box(at * CF(0, 4.5, 0), V(26, 9, 9), color, M.CorrodedMetal)
	for i = -2, 2 do
		k:box(at * CF(i * 5, 4.5, 0), V(1.6, 8.2, 9.4), color:Lerp(C.DarkRust, 0.35), M.Metal)
	end
	for sy = 0, 1 do
		k:box(at * CF(0, 0.35 + sy * 8.4, 0), V(26.4, 0.7, 9.6), C.DarkRust, M.CorrodedMetal)
	end
end

function Props.containers(k, rng)
	container(k, A(0, rng:NextNumber(-0.1, 0.1), 0), pick(rng, PAINTS))
	if rng:NextNumber() < 0.6 then
		container(k, CF(rng:NextNumber(-4, 4), 9, 0.5) * A(0, rng:NextNumber(-0.25, 0.25), 0), pick(rng, PAINTS))
	end
end
Props.container = container

function Props.shack(k, rng)
	local w, d, h = rng:NextNumber(15, 19), 13, 9
	for i = 0, 5 do -- patchwork walls
		local x = -w / 2 + (i + 0.5) * w / 6
		k:box(CF(x, h / 2, d / 2) * A(0, 0, rng:NextNumber(-0.03, 0.03)), V(w / 6, h + rng:NextNumber(-1, 0.6), 0.5),
			i % 2 == 0 and C.OldWood or C.PaleRust, i % 2 == 0 and M.WoodPlanks or M.CorrodedMetal)
		if i ~= 2 and i ~= 3 then
			k:box(CF(x, h / 2, -d / 2), V(w / 6, h, 0.5), i % 2 == 0 and C.FadedTeal or C.Wood, M.WoodPlanks)
		end
	end
	for s = -1, 1, 2 do
		k:box(CF(s * w / 2, h / 2, 0), V(0.5, h, d), C.Wood, M.WoodPlanks)
	end
	k:box(CF(0, 0.4, 0), V(w, 0.8, d), C.Wood, M.WoodPlanks)
	k:box(CF(0, h - 1, -d / 2), V(w / 3, 2, 0.5), C.Wood, M.WoodPlanks)
	k:box(CF(0, h + 0.9, -1.5) * A(-0.14, 0, 0), V(w + 3, 0.5, d + 6), C.Rust, M.CorrodedMetal)
	k:box(CF(-w / 4, h + 1.5, 1) * A(-0.14, 0.1, 0), V(6, 0.4, 7), C.Teal, M.CorrodedMetal)
	for s = -1, 1, 2 do
		k:box(CF(s * (w / 2), h / 2, -d / 2 - 3.4), V(0.7, h, 0.7), C.Wood, M.Wood)
	end
	k:pipe(V(w / 4, h, 3), V(w / 4, h + 6, 3), 1, C.DarkSteel, M.CorrodedMetal)
	local lamp = k:ball(CF(0, h - 1.6, -d / 2 - 1.4), 1.1, C.Lamp, M.Neon)
	k:light(lamp, C.Lamp, 26, 1.4)
end

function Props.waterTower(k, rng)
	local h = rng:NextNumber(24, 32)
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			k:beam(V(sx * 7, -1, sz * 7), V(sx * 5, h, sz * 5), 1, C.DarkRust, M.CorrodedMetal)
		end
		k:beam(V(sx * 6.6, 4, -6.6), V(sx * 5.6, h * 0.7, 5.6), 0.4, C.Steel, M.Metal)
		k:beam(V(sx * 6.6, 4, 6.6), V(sx * 5.6, h * 0.7, -5.6), 0.4, C.Steel, M.Metal)
		k:beam(V(-6.6, 4, sx * 6.6), V(5.6, h * 0.7, sx * 5.6), 0.4, C.Steel, M.Metal)
	end
	k:cyl(CF(0, h + 0.4, 0), 0.8, 17, C.OldWood, M.WoodPlanks)
	k:cyl(CF(0, h + 7, 0), 13, 14, C.FadedTeal, M.CorrodedMetal)
	for i = 0, 2 do
		k:cyl(CF(0, h + 2.4 + i * 4.4, 0), 0.6, 14.4, C.DarkRust, M.Metal)
	end
	k:cyl(CF(0, h + 14, 0), 1.2, 11, C.Rust, M.CorrodedMetal)
	k:cyl(CF(0, h + 15.2, 0), 1.2, 6, C.Rust, M.CorrodedMetal)
	k:pipe(V(0, 0, 0), V(0, h, 0), 1.4, C.Steel, M.CorrodedMetal)
end

function Props.pumpjack(k, rng)
	local tilt = rng:NextNumber(-0.25, 0.25)
	k:box(CF(0, 0.6, 0), V(8, 1.4, 26), C.Concrete, M.Concrete)
	for sx = -1, 1, 2 do
		k:beam(V(sx * 3, 1, -4), V(sx * 0.8, 15, 0), 0.9, C.Rust, M.CorrodedMetal)
		k:beam(V(sx * 3, 1, 4), V(sx * 0.8, 15, 0), 0.9, C.Rust, M.CorrodedMetal)
		k:roll(CF(sx * 2.8, 4.5, 9.5), 0.9, 7, C.DarkSteel, M.Metal)
	end
	local arm = CF(0, 15.6, 0) * A(tilt, 0, 0)
	k:box(arm, V(1.6, 2, 25), C.Yellow, M.CorrodedMetal)
	k:box(arm * CF(0, -0.8, -13), V(1.8, 6, 2.6), C.Yellow, M.CorrodedMetal)
	k:wedge(arm * CF(0, 3, -12.6), V(1.8, 2, 2), C.Yellow, M.CorrodedMetal)
	k:pipe((arm * CF(0, -3, -13.6)).Position, V(0, 0, -13.6), 0.4, C.Steel, M.Metal)
	k:beam((arm * CF(0, 0, 11)).Position, V(0, 4.5, 9.5), 0.7, C.DarkRust, M.Metal)
	k:box(CF(0, 3, 12), V(4, 4, 4), C.DarkSteel, M.DiamondPlate)
end

function Props.windmill(k, rng)
	local h = rng:NextNumber(26, 34)
	for sx = -1, 1, 2 do
		for sz = -1, 1, 2 do
			k:beam(V(sx * 4, -1, sz * 4), V(sx * 0.6, h, sz * 0.6), 0.6, C.OldWood, M.Wood)
		end
	end
	for i = 1, 3 do
		local r = 4 - i
		k:box(CF(0, h * i / 4.2, 0), V(r * 2 + 1, 0.4, r * 2 + 1), C.Wood, M.WoodPlanks)
	end
	k:roll(CF(0, h, 0) * A(0, pi / 2, 0), 5, 1.6, C.DarkSteel, M.Metal)
	k:box(CF(0, h, 6), V(0.3, 4, 6), C.Rust, M.CorrodedMetal)
	local fan = k:group("Fan", CF(0, h, -3)) -- players' machines make these turn
	for i = 1, 10 do
		local a = i / 10 * 2 * pi
		fan:box(A(0, 0, a) * CF(0, 4.4, 0) * A(0, 0.5, 0), V(1.9, 6, 0.2), i % 3 == 0 and C.Teal or C.Bone, M.Metal)
	end
	fan.parent.PrimaryPart = fan:roll(A(0, pi / 2, 0), 0.8, 2, C.DarkSteel, M.Metal)
	fan.parent:AddTag("Fan")
end

function Props.bones(k, rng)
	local n = rng:NextInteger(6, 8)
	for i = 1, n do
		local z = (i - n / 2) * 4.4
		local r = 6.5 * (0.55 + 0.45 * sin(i / n * pi))
		k:pipe(V(0, r * 1.5, z), V(0, r * 1.5, z + 4.4), 1.5, C.Bone, M.Sandstone)
		for sx = -1, 1, 2 do
			k:pipe(V(0, r * 1.5, z), V(sx * r, r * 1.05, z), 0.9, C.Bone, M.Sandstone)
			k:pipe(V(sx * r, r * 1.05, z), V(sx * r * 0.85, -1, z - 1), 0.8, C.Bone, M.Sandstone)
		end
	end
	local z = -n / 2 * 4.4 - 3
	k:box(CF(0, 5, z) * A(0.35, 0, 0), V(5, 4.4, 8), C.Bone, M.Sandstone)
	k:wedge(CF(0, 3.4, z - 6) * A(0.35, 0, 0), V(4, 3, 5), C.Bone, M.Sandstone)
	for sx = -1, 1, 2 do
		k:ball(CF(sx * 2.2, 5.6, z - 1.5), 1.9, C.DarkSteel, M.Slate)
		k:pipe(V(sx * 2, 7, z + 1), V(sx * 7, 10, z), 0.9, C.Bone, M.Sandstone)
		k:pipe(V(sx * 7, 10, z), V(sx * 8, 14, z - 2), 0.6, C.Bone, M.Sandstone)
	end
end

function Props.spools(k, rng)
	for i = 0, 1 do
		local at = CF(i * 7 - 3, i == 0 and 3.2 or 2.4, i * 2) * A(0, rng:NextNumber(-0.5, 0.5), i * pi / 2)
		for s = -1, 1, 2 do
			k:roll(at * CF(s * 2, 0, 0), 0.5, 6.4, C.OldWood, M.WoodPlanks)
		end
		k:roll(at, 3.6, 3.4, C.DarkSteel, M.Metal)
	end
end

local SLOGANS = {
	"RUST NEVER SLEEPS", "STEAL HIS ENGINE", "SPARE PARTS AHEAD", "BIG AL'S SCRAP", "NO BRAKES NO TEARS",
	"WHEELS: 2 FOR 1", "HONK IF BROKEN", "LAST GAS EVER",
}
function Props.billboard(k, rng)
	for sx = -1, 1, 2 do
		k:beam(V(sx * 9, -1, 1), V(sx * 9, 21, 1), 1, C.OldWood, M.Wood)
		k:beam(V(sx * 9, 0, 9), V(sx * 9, 15, 1), 0.7, C.OldWood, M.Wood)
	end
	local tilt = A(0, 0, rng:NextNumber(-0.05, 0.05))
	k:box(CF(0, 15, 0.6) * tilt, V(27, 12, 0.6), C.DarkRust, M.CorrodedMetal)
	local colors = { { C.Teal, C.Bone }, { C.Red, C.Yellow }, { C.Bone, C.Red }, { C.Yellow, C.DarkSteel } }
	local pair = pick(rng, colors)
	local face = k:box(CF(0, 15, 0.1) * tilt, V(25.6, 10.6, 0.5), pair[1], M.Metal)
	k:text(face, Enum.NormalId.Front, pick(rng, SLOGANS), pair[2])
	k:box(CF(0, 8.4, -1), V(27, 0.3, 2.4), C.Wood, M.WoodPlanks)
	for i = -1, 1 do
		k:box(CF(i * 8, 21.6, -1.6) * A(0.5, 0, 0), V(1.6, 0.7, 1.4), C.Lamp, M.Neon)
	end
end

function Props.mast(k, _rng)
	for i = 0, 6 do
		local y = i * 9
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				k:box(CF(sx * 1.6, y + 4.5, sz * 1.6), V(0.5, 9, 0.5), i % 2 == 0 and C.Red or C.Bone, M.Metal)
			end
			k:beam(V(-1.6, y, sx * 1.6), V(1.6, y + 9, sx * 1.6), 0.3, C.Steel, M.Metal)
		end
	end
	k:cyl(CF(0, 68, 0), 10, 0.5, C.Steel, M.Metal)
	k:light(k:ball(CF(0, 73, 0), 1.6, C.Hot, M.Neon), C.Hot, 30, 2)
	k:cyl(CF(0, 48, -3) * A(1.2, 0, 0), 1, 8, C.Bone, M.Metal)
	for i = 0, 2 do
		local a = i / 3 * 2 * pi
		k:pipe(V(cos(a) * 30, 0, sin(a) * 30), V(0, 58, 0), 0.2, C.DarkSteel, M.Metal)
	end
end

function Props.lamp(k, _rng)
	k:pipe(V(0, -1, 0), V(0, 17, 0), 0.8, C.DarkRust, M.CorrodedMetal)
	k:beam(V(0, 16.6, 0), V(0, 18, -6), 0.5, C.DarkRust, M.CorrodedMetal)
	k:box(CF(0, 17.7, -6.4), V(2, 0.8, 3), C.DarkSteel, M.Metal)
	k:light(k:box(CF(0, 17.2, -6.4), V(1.5, 0.3, 2.4), C.Lamp, M.Neon), C.Lamp, 38, 1.5)
end

function Props.flags(k, rng)
	for i = -1, 1 do
		local h = rng:NextNumber(13, 17)
		k:pipe(V(i * 6, -1, 0), V(i * 6, h, 0), 0.5, C.OldWood, M.Wood)
		local color = pick(rng, { C.Red, C.Yellow, C.Teal })
		k:box(CF(i * 6 + 2.4, h - 2, 0) * A(0, 0.25, -0.05), V(4.6, 3.2, 0.15), color, M.Fabric)
		k:wedge(CF(i * 6 + 5.6, h - 2.3, -0.8) * A(0, 0.25 + pi / 2, 0), V(0.15, 2.4, 2.4), color, M.Fabric)
	end
end

-- Tower crane with an electromagnet holding a wreck.
function Props.crane(k, rng)
	for i = 0, 5 do
		local y = i * 10
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				k:box(CF(sx * 3, y + 5, sz * 3), V(0.9, 10, 0.9), C.Yellow, M.CorrodedMetal)
			end
			k:beam(V(-3, y, sx * 3), V(3, y + 10, sx * 3), 0.5, C.Yellow, M.CorrodedMetal)
			k:beam(V(sx * 3, y, 3), V(sx * 3, y + 10, -3), 0.5, C.Yellow, M.CorrodedMetal)
		end
	end
	k:box(CF(0, 62, 0), V(9, 6, 9), C.Rust, M.CorrodedMetal)
	k:box(CF(0, 62.5, -4.7), V(6, 3, 0.4), C.Cool, M.Glass)
	k:box(CF(0, 66, -22), V(3, 3, 62), C.Yellow, M.CorrodedMetal)
	k:box(CF(0, 65, 16), V(6, 6, 7), C.Concrete, M.Concrete)
	k:beam(V(0, 76, 0), V(0, 66, -46), 0.4, C.DarkSteel, M.Metal)
	k:beam(V(0, 76, 0), V(0, 66, 16), 0.4, C.DarkSteel, M.Metal)
	k:beam(V(0, 65, 0), V(0, 77, 0), 1.2, C.Yellow, M.CorrodedMetal)
	k:pipe(V(0, 65, -40), V(0, 47, -40), 0.4, C.DarkSteel, M.Metal)
	k:cyl(CF(0, 46, -40), 2.4, 8, C.DarkSteel, M.Metal)
	k:cyl(CF(0, 44.7, -40), 0.4, 7, C.Cool, M.Neon)
	carBody(k, CF(0, 39, -40) * A(0.2, 0.5, 0.12), C.Teal, rng)
end

function Props.silo(k, rng)
	local color = pick(rng, { C.Bone, C.PaleRust, C.FadedTeal })
	for i = 0, 4 do
		k:cyl(CF(0, 3.6 + i * 7, 0), 7, 15, color, M.CorrodedMetal)
		k:cyl(CF(0, 7 + i * 7, 0), 0.6, 15.5, C.DarkRust, M.Metal)
	end
	k:ball(CF(0, 35, 0), 15, color, M.Metal)
	k:box(CF(0, 18, -7.8), V(1.6, 36, 0.4), C.DarkSteel, M.DiamondPlate)
	k:pipe(V(5, 33, 0), V(17, 0, 0), 1.6, C.Steel, M.CorrodedMetal)
end

return Props
