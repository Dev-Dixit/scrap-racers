-- Builds Rustbowl Canyon when the server starts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Kit = require(Shared.Kit)
local Layout = require(Shared.Layout)
local Track = require(Shared.Track)
local Landscape = require(script.Parent.Landscape)
local Landmarks = require(script.Parent.Landmarks)
local Props = require(script.Parent.Props)
local Roadworks = require(script.Parent.Roadworks)

local V, A = Vector3.new, CFrame.Angles
local HALF = Config.Track.HalfWidth

local Builder = {}

-- What may stand where. `near` props sit by the road, `far` ones need elbow room.
local SMALL = { "barrels", "tyres", "cactus", "cactus", "rocks", "rocks", "bush", "bush", "deadTree", "spools", "wreck", "flags" }
local BIG = {
	Yard = { "wreckStack", "scrapHeap", "containers", "shack", "silo", "wreckStack" },
	Wild = { "rocks", "bones", "deadTree", "windmill", "billboard", "wreck", "rocks" },
	Oil = { "pumpjack", "waterTower", "silo", "containers", "pumpjack", "mast" },
}
local ROOM = { mast = 6, bones = 18, containers = 15, billboard = 13, pumpjack = 14, scrapHeap = 13 }

local function theme(s)
	local f = s / Track.Length
	if f < 0.09 or f > 0.93 or (s > Track.PlaneTo and s < Track.ShortFrom + 100) then
		return BIG.Yard
	elseif (f > 0.3 and f < 0.42) or f > 0.8 then
		return BIG.Oil
	end
	return BIG.Wild
end

local function inStandArea(s)
	local d = Track.wrapDelta(s)
	return d > -235 and d < 120
end

local function scatter(kit)
	local rng = Random.new(Config.World.Seed)
	local spots = {}
	local function place(name, s, lat)
		local x, _, z, tx, tz = Track.point(s, lat)
		local room = ROOM[name] or 9
		if Landscape.edge(x, z) < room or Landscape.riverCut(x, z) > 0.01 then
			return
		end
		local ground, _, cliff = Landscape.height(x, z)
		if not ground or cliff > 0.05 then
			return
		end
		for _, spot in spots do
			if (spot[1] - x) ^ 2 + (spot[2] - z) ^ 2 < (spot[3] + room) ^ 2 then
				return
			end
		end
		-- sink slightly on slopes so nothing floats
		for _, d in { -room * 0.5, room * 0.5 } do
			ground = math.min(ground, Landscape.ground(x + d, z), Landscape.ground(x, z + d))
		end
		table.insert(spots, { x, z, room })
		local side = lat > 0 and 1 or -1
		local face = CFrame.lookAt(V(x, ground, z), V(x + tz * side, ground, z - tx * side))
		if name == "billboard" then
			face *= A(0, side * 0.7, 0) -- turned towards oncoming cars
		end
		Props[name](kit:group(name, face * A(0, rng:NextNumber(-0.2, 0.2), 0)), rng)
	end
	-- reserved places
	table.insert(spots, { Layout.Garage.x, Layout.Garage.z, 46 })
	for _, s in { (Track.PlaneFrom + Track.PlaneTo) / 2 + 30 } do
		for side = -1, 1, 2 do
			local x, _, z = Track.point(s, side * 72)
			table.insert(spots, { x, z, 42 })
		end
	end
	local cx, _, cz = Track.point(Track.PlaneTo + 34, -62)
	table.insert(spots, { cx, cz, 24 })
	for side = -1, 1, 2 do
		if side < 0 then
			table.insert(spots, { 0, 0, 0 })
		end
		local s = side > 0 and 20 or 0
		while s < Track.Length do
			local stands = side > 0 and inStandArea(s)
			if not stands then
				if rng:NextNumber() < 0.62 then
					place(SMALL[rng:NextInteger(1, #SMALL)], s, side * (HALF + rng:NextNumber(10, 24)))
				end
				if rng:NextNumber() < 0.5 then
					local list = theme(s)
					place(list[rng:NextInteger(1, #list)], s, side * (HALF + rng:NextNumber(28, 66)))
				end
			end
			s += rng:NextNumber(Config.World.ScatterMin, Config.World.ScatterMax)
		end
	end
	-- lamps in a loose rhythm
	for s = 60, Track.Length, 190 do
		place("lamp", s, (s // 190 % 2 == 0 and 1 or -1) * (HALF + 9.5))
	end
end

-- `rest` is called between chunks of work; pass task.wait-like pacing or an empty function.
function Builder.build(parent, terrain, rest)
	Landscape.write(terrain, rest)
	Landmarks.arch(terrain)
	rest()
	local world = Instance.new("Folder")
	world.Name = "World"
	local kit = Kit.new(world)
	for _, step in {
		Roadworks.build, Landmarks.start, Landmarks.garage, Landmarks.aircraft,
		Landmarks.crusherAlley, Landmarks.riverJump, scatter,
	} do
		step(kit)
		rest()
	end
	world.Parent = parent
	return world
end

return Builder
