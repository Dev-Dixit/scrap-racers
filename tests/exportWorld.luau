-- Builds the world without Roblox and saves it as JSON for the previewer (tools/preview).
-- Usage: lune run tests/exportWorld <output file>
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local H = require("./harness")
local env = require("./robloxEnv")
local g = H.fresh(env)
local t0 = os.clock()
local balls, voxels, tiles = {}, 0, 0
local terrain = {}
function terrain:SetMaterialColor() end
function terrain:WriteVoxels(region, size, materials, fill)
	tiles += 1
	voxels += #materials * #materials[1] * #materials[1][1]
	assert(region.Size.Y / size == #materials[1] and #fill == #materials, "tile shape")
end
function terrain:FillBall(p, r, m)
	table.insert(balls, { p.X, p.Y, p.Z, r, m.Name })
end
local Builder = g.require(g.server.World.Builder)
print("fields ready", os.clock() - t0)
local world = Builder.build(env.Instance.new("Folder"), terrain, function() end)
print("built", os.clock() - t0, "tiles", tiles, "voxels", voxels)

local parts, counts, texts = {}, {}, {}
for _, item in world:GetDescendants() do
	if item:IsA("BasePart") then
		local shape = item.ClassName == "WedgePart" and "Wedge" or item.Shape.Name
		local c = item.Color
		local group = item.Parent.Name
		counts[group] = (counts[group] or 0) + 1
		local label = item:FindFirstChildWhichIsA("SurfaceGui")
		table.insert(parts, { shape, { item.CFrame:GetComponents() }, { item.Size.X, item.Size.Y, item.Size.Z },
			{ c.R, c.G, c.B }, item.Material.Name, item:FindFirstChildWhichIsA("PointLight") ~= nil,
			label and { label.Face.Name, label.TextLabel.Text } or nil })
	end
end
print("parts", #parts)
local list = {}
for k, v in counts do
	table.insert(list, k .. "=" .. v)
end
table.sort(list)
print(table.concat(list, " "))

local L = g.require(g.server.World.Landscape)
local Track = g.require(g.shared.Track)
local Layout = g.require(g.shared.Layout)
local b, step = L.Bounds, 6
local heights = {}
for z = b.minZ, b.maxZ, step do
	for x = b.minX, b.maxX, step do
		local h = L.height(x, z)
		table.insert(heights, h and math.round(h * 100) / 100 or -999)
	end
end
local road = {}
for _, p in Track.Main do
	table.insert(road, { p.x, p.y, p.z, p.tx, p.tz, p.s })
end
fs.writeFile(process.args[1], serde.encode("json", {
	parts = parts, balls = balls, bounds = b, step = step, heights = heights, road = road, garage = Layout.Garage,
	marks = { gap = Track.GapFrom, plane = Track.PlaneFrom, arch = Track.ArchAt, short = Track.ShortFrom, length = Track.Length },
}))
