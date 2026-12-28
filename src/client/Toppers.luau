-- Roof ornaments. Built around the middle of the roof, looking along -Z like the car.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Kit)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi = math.pi
local ORANGE, YELLOW, GREEN = Color3.fromRGB(236, 104, 34), Color3.fromRGB(250, 208, 50), Color3.fromRGB(90, 230, 120)
local GOLD = Color3.fromRGB(232, 184, 62)

local Build = {}

function Build.Cone(k)
	k:box(CF(0, 0.15, 0), V(2, 0.3, 2), ORANGE, M.SmoothPlastic)
	for i = 0, 4 do
		k:cyl(CF(0, 0.5 + i * 0.45, 0), 0.46, 1.5 - i * 0.28, i % 2 == 1 and C.Bone or ORANGE, M.SmoothPlastic)
	end
end

function Build.Flag(k)
	k:pipe(V(0, 0, 0.8), V(0, 3, 0.8), 0.18, C.Steel, M.Metal)
	k:wedge(CF(0, 2.4, 1.9) * A(0, pi, 0), V(0.12, 1.1, 2), C.Red, M.Fabric)
	k:ball(CF(0, 3, 0.8), 0.4, C.Yellow, M.Metal)
end

function Build.Cactus(k)
	k:cyl(CF(0, 0.35, 0), 0.7, 1.5, C.PaleRust, M.Concrete)
	k:cyl(CF(0, 1.7, 0), 2.1, 0.9, C.Cactus, M.Grass)
	k:ball(CF(0, 2.75, 0), 0.9, C.Cactus, M.Grass)
	for s = -1, 1, 2 do
		k:box(CF(s * 0.65, 1.4 + s * 0.25, 0), V(0.9, 0.45, 0.45), C.Cactus, M.Grass)
		k:cyl(CF(s * 1, 1.75 + s * 0.25, 0), 1, 0.5, C.Cactus, M.Grass)
	end
	k:ball(CF(0.1, 3.2, 0), 0.45, C.Red, M.Fabric)
end

function Build.Duck(k)
	k:ball(CF(0, 0.9, 0.2), 2, YELLOW, M.SmoothPlastic)
	k:wedge(CF(0, 1.3, 1.3), V(0.9, 0.8, 0.8), YELLOW, M.SmoothPlastic)
	k:ball(CF(0, 2.2, -0.5), 1.35, YELLOW, M.SmoothPlastic)
	k:box(CF(0, 2.1, -1.25), V(0.8, 0.22, 0.6), ORANGE, M.SmoothPlastic)
	for s = -1, 1, 2 do
		k:ball(CF(s * 0.4, 2.45, -1), 0.26, C.Rubber, M.SmoothPlastic)
		k:box(CF(s * 0.95, 1, 0.3) * A(0.3, 0, 0), V(0.3, 0.8, 1.2), YELLOW, M.SmoothPlastic)
	end
end

function Build.Skull(k)
	k:box(CF(0, 1.3, 0) * A(0.2, 0, 0), V(1.4, 1.2, 1.1), C.Bone, M.Sandstone)
	k:box(CF(0, 0.6, -0.6) * A(0.35, 0, 0), V(0.8, 1.1, 0.8), C.Bone, M.Sandstone)
	for s = -1, 1, 2 do
		k:ball(CF(s * 0.38, 1.35, -0.5), 0.4, C.Rubber, M.SmoothPlastic)
		k:pipe(V(s * 0.6, 1.6, 0), V(s * 1.7, 1.9, 0), 0.42, C.OldWood, M.Wood)
		k:pipe(V(s * 1.7, 1.9, 0), V(s * 2, 2.8, -0.2), 0.28, C.Bone, M.Wood)
	end
end

function Build.Propeller(k)
	k:ball(CF(0, 0.2, 0), 2.2, C.Red, M.Fabric)
	k:box(CF(0, 0.2, -1.2), V(1.6, 0.18, 1), C.Teal, M.Fabric)
	k:cyl(CF(0, 1.6, 0), 0.7, 0.22, C.Steel, M.Metal)
	k:box(CF(0, 1.95, 0) * A(0, 0.5, 0.12), V(2.8, 0.12, 0.45), C.Yellow, M.SmoothPlastic)
	k:ball(CF(0, 2, 0), 0.4, C.Red, M.SmoothPlastic)
end

function Build.Saucer(k)
	k:cyl(CF(0, 0.4, 0), 0.8, 0.5, C.DarkSteel, M.Metal)
	k:cyl(CF(0, 1, 0), 0.4, 3, C.Steel, M.Metal)
	k:cyl(CF(0, 1.3, 0), 0.3, 2.1, C.Steel, M.Metal)
	k:ball(CF(0, 1.4, 0), 1.4, GREEN, M.Glass)
	for i = 0, 7 do
		k:ball(A(0, i * pi / 4, 0) * CF(0, 1, 1.45), 0.28, i % 2 == 0 and C.Cool or C.Hot, M.Neon)
	end
end

function Build.Crown(k)
	k:cyl(CF(0, 0.3, 0), 0.5, 2.6, GOLD, M.Metal)
	for i = 0, 7 do
		local at = A(0, i * pi / 4, 0)
		k:box(at * CF(0, 0.9, 1.12), V(0.75, 1, 0.22), GOLD, M.Metal)
		k:box(at * CF(0, 1.45, 1.12) * A(0, 0, pi / 4), V(0.5, 0.5, 0.2), GOLD, M.Metal)
		k:ball(at * CF(0, 0.5, 1.28), 0.36, ({ C.Red, C.Cool })[i % 2 + 1], M.Neon)
	end
	k:ball(CF(0, 0.7, 0), 1.9, C.Red, M.Fabric)
end

function Build.Trophy(k)
	k:box(CF(0, 0.3, 0), V(1.5, 0.6, 1.5), C.DarkRust, M.Wood)
	k:cyl(CF(0, 0.9, 0), 0.7, 0.4, GOLD, M.Metal)
	k:ball(CF(0, 1.75, 0), 1.6, GOLD, M.Metal)
	k:cyl(CF(0, 2.15, 0), 0.8, 1.7, GOLD, M.Metal)
	k:cyl(CF(0, 2.56, 0), 0.06, 1.4, C.DarkRust, M.Metal)
	for s = -1, 1, 2 do
		k:pipe(V(s * 0.8, 2.3, 0), V(s * 1.4, 2.2, 0), 0.22, GOLD, M.Metal)
		k:pipe(V(s * 1.4, 2.2, 0), V(s * 0.7, 1.4, 0), 0.22, GOLD, M.Metal)
	end
end

function Build.Vulture(k)
	k:ball(CF(0, 1.2, 0.2), 1.7, C.DarkSteel, M.Fabric)
	k:box(CF(0, 1.9, -0.3), V(1.1, 0.5, 0.9), C.Bone, M.Fabric)
	k:pipe(V(0, 1.9, -0.4), V(0, 2.4, -1), 0.4, C.PaleRust, M.SmoothPlastic)
	k:ball(CF(0, 2.6, -1.1), 0.85, C.PaleRust, M.SmoothPlastic)
	k:wedge(CF(0, 2.45, -1.7) * A(0, 0, pi), V(0.3, 0.4, 0.7), C.Yellow, M.SmoothPlastic)
	for s = -1, 1, 2 do
		k:ball(CF(s * 0.32, 2.7, -1.38), 0.2, C.Rubber, M.SmoothPlastic)
		k:box(CF(s * 1.05, 1.5, 0.4) * A(0.25, 0, s * 0.35), V(0.3, 1.7, 1.5), C.DarkSteel, M.Fabric)
		k:pipe(V(s * 0.4, 0.6, 0), V(s * 0.4, 0, -0.1), 0.2, C.Yellow, M.SmoothPlastic)
	end
	k:box(CF(0, 0.8, 1.3) * A(0.4, 0, 0), V(0.9, 0.2, 1), C.DarkSteel, M.Fabric)
end

function Build.Scorpion(k)
	local shell, dark = Color3.fromRGB(196, 92, 34), Color3.fromRGB(92, 42, 26)
	k:ball(CF(0, 0.6, 0.2), 1.2, shell, M.SmoothPlastic)
	k:ball(CF(0, 0.6, -0.5), 1, shell, M.SmoothPlastic)
	local last = V(0, 0.7, 0.7)
	for i, at in { V(0, 1.2, 1.3), V(0, 1.9, 1.5), V(0, 2.6, 1.2), V(0, 2.9, 0.5) } do
		k:pipe(last, at, 0.6 - i * 0.07, i % 2 == 0 and shell or dark, M.SmoothPlastic)
		last = at
	end
	k:pipe(last, V(0, 2.5, -0.1), 0.2, C.Bone, M.SmoothPlastic)
	for s = -1, 1, 2 do
		k:pipe(V(s * 0.4, 0.6, -0.7), V(s * 1.1, 0.7, -1.3), 0.25, dark, M.SmoothPlastic)
		k:box(CF(s * 1, 0.8, -1.8) * A(0, s * 0.35, 0), V(0.28, 0.45, 0.9), shell, M.SmoothPlastic)
		k:box(CF(s * 1.4, 0.8, -1.7) * A(0, s * -0.1, 0), V(0.22, 0.4, 0.8), shell, M.SmoothPlastic)
		k:ball(CF(s * 0.2, 1, -0.85), 0.2, C.Rubber, M.SmoothPlastic)
		for i = -1, 1 do
			k:pipe(V(s * 0.4, 0.6, i * 0.45), V(s * 1.4, 0, i * 0.7 + 0.1), 0.17, dark, M.SmoothPlastic)
		end
	end
end

return Build
