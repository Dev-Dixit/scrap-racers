-- Everything in the canyon that moves by itself: crusher blocks, windmills, tumbleweeds, birds.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Crushers = require(Shared.Crushers)
local Kit = require(Shared.Kit)
local Track = require(Shared.Track)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles

local Scenery = {}
local blocks, weeds, birds, fans = {}, {}, {}, {}
local rng = Random.new()

function Scenery.build(parent)
	local kit = Kit.new(parent)
	local H = Config.Crushers
	for i, ss in Track.Crushers do
		local x, y, z, tx, tz = Track.shortPoint(ss, 0)
		local k = kit:group("CrusherBlock")
		local width = Config.Track.ShortcutHalfWidth * 2
		local body = k:box(CF(0, 7, 0), V(width, 12, H.HalfLength * 2), C.DarkRust, M.CorrodedMetal)
		k:box(CF(0, 0.6, 0), V(width + 0.4, 1.2, H.HalfLength * 2 + 0.4), C.DarkSteel, M.DiamondPlate)
		for s = 0, 7 do
			for side = -1, 1, 2 do
				k:box(
					CF(-width / 2 + 2 + s * width / 8, 3, side * (H.HalfLength + 0.1)) * A(0, 0, 0.6), V(1.8, 3.4, 0.3),
					C.Yellow, M.Metal
				)
			end
		end
		local lights = {}
		for side = -1, 1, 2 do
			table.insert(lights, k:box(CF(0, 9, side * (H.HalfLength + 0.2)), V(8, 1.4, 0.5), C.DarkSteel, M.Neon))
		end
		k.parent.PrimaryPart = body
		blocks[i] = {
			model = k.parent, lights = lights, phase = "Open",
			base = CFrame.lookAt(V(x, y, z), V(x + tx, y, z + tz)) * CF(0, 7, 0), at = V(x, y, z),
		}
	end
	for i = 1, Config.World.Tumbleweeds do
		local k = kit:group("Tumbleweed")
		local core = k:ball(CF(), 3, C.DryBush, M.Grass)
		core.Transparency = 0.5
		for j = 0, 6 do
			k:box(A(j * 0.9, j * 1.7, j) * CF(0, 0, 0), V(0.2, 4.2, 0.2), C.DryBush, M.Wood)
			k:box(A(j * 1.3, j * 0.6, j) * CF(1.3, 0, 0), V(0.2, 2.6, 0.2), C.OldWood, M.Wood)
		end
		k.parent.PrimaryPart = core
		weeds[i] = { model = k.parent, left = 0, roll = 0, hop = rng:NextNumber() * 6 }
	end
	for i = 1, Config.World.Birds do
		local k = kit:group("Bird")
		local body = k:box(CF(), V(0.8, 0.6, 3), C.Rubber, M.SmoothPlastic)
		k.parent.PrimaryPart = body
		local wings = {}
		for side = -1, 1, 2 do
			table.insert(wings, k:box(CF(side * 2.4, 0, 0), V(4.4, 0.15, 1.5), C.Rubber, M.SmoothPlastic))
		end
		birds[i] = { body = body, wings = wings, a = i * 0.8, r = 60 + i * 11, h = 120 + (i * 37) % 60, speed = 0.16 + (i % 3) * 0.03 }
	end
	local function add(model)
		fans[model] = rng:NextNumber(1, 2.4)
	end
	CollectionService:GetInstanceAddedSignal("Fan"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Fan"):Connect(function(model)
		fans[model] = nil
	end)
	for _, model in CollectionService:GetTagged("Fan") do
		add(model)
	end
end

local function spawnWeed(weed, near)
	local s = near + rng:NextNumber(150, 420)
	local side = rng:NextNumber() < 0.5 and -1 or 1
	local x, y, z, tx, tz = Track.point(s, side * -46)
	weed.pos, weed.ground = V(x, y, z), y + 1.6
	local speed = rng:NextNumber(14, 24)
	weed.vel = V(-tz * side, 0, tx * side) * speed + V(tx, 0, tz) * rng:NextNumber(-6, 6)
	weed.left = 92 / speed
end

-- time: the race clock; dist: where the player is along the track; onSlam(position) for sound and shake
function Scenery.update(time, dt, camera, dist, onSlam)
	for i, block in blocks do
		local gap, phase = Crushers.gap(i, time)
		if phase == "Down" and block.phase ~= "Down" and onSlam then
			onSlam(block.at)
		end
		if phase ~= block.phase then
			for _, light in block.lights do
				light.Color = phase == "Open" and C.Cool or C.Hot
			end
			block.phase = phase
		end
		block.model:PivotTo(block.base * CF(0, gap, 0))
	end
	local eye = camera.CFrame.Position
	for model, speed in fans do
		local hub = model.PrimaryPart
		if hub and (hub.Position - eye).Magnitude < 420 then
			model:PivotTo(hub.CFrame * A(speed * dt, 0, 0))
		end
	end
	for _, weed in weeds do
		weed.left -= dt
		if weed.left <= 0 then
			spawnWeed(weed, dist or 0)
		end
		weed.hop += dt
		weed.roll += dt * weed.vel.Magnitude / 2
		weed.pos += weed.vel * dt
		local y = weed.ground + math.abs(math.sin(weed.hop * 3.1)) * 2.4
		local flat = V(weed.pos.X, y, weed.pos.Z)
		weed.model:PivotTo(CFrame.lookAt(flat, flat + weed.vel) * A(-weed.roll, 0, 0))
	end
	for _, bird in birds do
		bird.a += bird.speed * dt
		local a = bird.a
		local at = CF(eye.X + math.cos(a) * bird.r, bird.h + math.sin(a * 3) * 6 + 40, eye.Z - 160 + math.sin(a) * bird.r)
			* A(0, -a + math.pi, 0) * A(0, 0, 0.25)
		bird.body.CFrame = at
		local flap = math.sin(a * 40) * math.max(0, math.sin(a * 5)) * 0.6 + 0.12
		for i, wing in bird.wings do
			local side = i == 1 and -1 or 1
			wing.CFrame = at * A(0, 0, side * flap) * CF(side * 2.4, 0, 0)
		end
	end
end

return Scenery
