-- Checks the canyon against the road: nothing may poke through or stand on it.
local H = require("./harness")
local g = H.fresh(require("./robloxEnv"))
local env = require("./robloxEnv")
env.Vector3 = require("@lune/roblox").Vector3
local Track, Land = g.require(g.shared.Track), g.require(g.server.World.Landscape)
H.test("the ground stays below the road and the alley", function()
	for s = 0, Track.Length, 9 do
		for lat = -26, 26, 6.5 do
			local x, y, z = Track.point(s, lat)
			H.ok(Land.ground(x, z) < y - 0.6, `ground at {s}, {lat}: {Land.ground(x, z) - y}`)
		end
	end
	for ss = 0, Track.ShortcutLength, 9 do
		for _, lat in { -15, 0, 15 } do
			local x, y, z = Track.shortPoint(ss, lat)
			H.ok(Land.ground(x, z) < y - 0.6, `alley at {ss}, {lat}: {Land.ground(x, z) - y}`)
		end
	end
end)
H.test("nothing solid stands where cars or the camera go", function()
	local terrain = { SetMaterialColor = function() end, WriteVoxels = function() end, FillBall = function(_, p, r)
		local x, z = p.X, p.Z
		local _, lat, _, y = Track.projectMain(x, z)
		H.ok(math.abs(lat) - r > 25 or p.Y - r > y + 25, "the arch is too low")
	end }
	local root = g.require(g.server.World.Builder).build(env.Instance.new("Folder"), terrain, function() end)
	local bad, total = {}, 0
	local ignore = { Road = true, Alley = true, LaunchPads = true, StartLine = true, GridSlot = true }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
			local group = d.Parent.Name
			local f, size = d.CFrame, d.Size / 2
			for _, sx in { -1, 0, 1 } do
				for _, sy in { -1, 0, 1 } do
					for _, sz in { -1, 0, 1 } do
						local p = f * env.Vector3.new(sx * size.X, sy * size.Y, sz * size.Z)
						local short, _, lat, half, y = Track.locate(p.X, p.Z)
						local h = p.Y - y
						if math.abs(lat) < half - 0.5 and h > 0.6 and h < 14 and not ignore[group] then
							bad[group .. (short and "(alley)" or "")] = `lat {math.floor(lat)} height {math.floor(h)}`
						end
					end
				end
			end
		end
	end
	local list = {}
	for k, v in bad do
		table.insert(list, k .. ": " .. v)
	end
	print(`        {total} parts`)
	H.eq(table.concat(list, "; "), "", "in the way")
	H.ok(total < 11000, "too many parts for phones")
end)
if H.finish() > 0 then
	error("tests failed", 0)
end
