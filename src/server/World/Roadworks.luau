-- The road surface, its barriers, corner signs and launch pads. Follows Track exactly,
-- because the cars drive on that maths and not on these parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Kit = require(Shared.Kit)
local Track = require(Shared.Track)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local HALF, SHORT_HALF = Config.Track.HalfWidth, Config.Track.ShortcutHalfWidth
local SAND = Config.Track.SandFrom

local Roadworks = {}

local function plate(k, p, q, lat, width, lift, color, material, grow)
	local a = V(p.x - p.tz * lat, p.y, p.z + p.tx * lat)
	local b = V(q.x - p.tz * lat, q.y, q.z + p.tx * lat)
	local length = (b - a).Magnitude + grow
	k:box(CFrame.lookAt((a + b) / 2, b) * CF(0, lift - 0.75, 0), V(width, 1.5, length), color, material).CastShadow = false
end

local function insideShortcut(x, z)
	local ss, lat = Track.projectShort(x, z)
	return ss > 1 and ss < Track.ShortcutLength - 1 and math.abs(lat) < SHORT_HALF + 1
end

local function rail(k, a, b, i, tall)
	local mid = CFrame.lookAt((a + b) / 2, b)
	local len = (b - a).Magnitude + 0.8
	local style = math.floor(i / 9) % 4
	if style == 3 then -- concrete blocks
		k:box(mid * CF(0, 1.4, 0), V(1.8, 2.8, len - 1.6), i % 2 == 0 and C.Concrete or C.Red, M.Concrete)
	elseif style == 1 then -- half-buried tyres
		for t = -1, 1 do
			k:roll(mid * CF(0, 1.2, t * 5) * A(0, 0, 0), 1.3, 4.6, t == 0 and C.Bone or C.Rubber, M.Rubber)
		end
	else -- patched guard rail
		k:box(mid * CF(0, 2.3, 0), V(0.5, 1.7, len), i % 5 == 0 and C.FadedTeal or i % 3 == 0 and C.PaleRust or C.Rust, M.CorrodedMetal)
		k:box(CF(a) * mid.Rotation * CF(0, 1, 0), V(0.9, 4, 0.9), C.DarkSteel, M.Metal)
	end
	if tall then
		k:box(mid * CF(0, 5.2, 0), V(0.3, 0.6, len), C.DarkRust, M.CorrodedMetal)
	end
end

function Roadworks.build(kit)
	local main, count = Track.Main, Track.Count
	local group
	for i, p in main do
		if (i - 1) % 24 == 0 then
			group = kit:group("Road")
		end
		local q = main[i % count + 1]
		local k = group
		if not p.gap then
			local bend = math.abs(math.asin(math.clamp(p.tx * q.tz - p.tz * q.tx, -1, 1)))
			local lift = i % 2 * 0.03
			local ramp = p.y - p.base > 0.4
			local inner = HALF * SAND * 2
			if ramp then
				plate(k, p, q, 0, HALF * 2, lift, i % 2 == 0 and C.OldWood or C.Wood, M.WoodPlanks, 0.4)
			else
				plate(k, p, q, 0, inner, lift, C.Asphalt, M.Asphalt, 0.6 + 26 * bend)
				for side = -1, 1, 2 do
					plate(k, p, q, side * (HALF * SAND + 4), 8, lift + 0.02, C.Sand, M.Sand, 0.6 + 30 * bend)
				end
				if i % 3 == 0 then
					plate(k, p, q, 0, 0.8, 0.07, C.Yellow, M.Concrete, -7)
				end
				if i % 7 == 2 then -- repairs
					plate(k, p, q, (i * 5) % 24 - 12, 7, 0.06, C.DarkSteel, M.DiamondPlate, -8)
				end
			end
			for side = -1, 1, 2 do
				local lat = side * (HALF + 1)
				local a = V(p.x - p.tz * lat, p.y, p.z + p.tx * lat)
				local b = V(q.x - q.tz * lat, q.y, q.z + q.tx * lat)
				local m = (a + b) / 2
				if not insideShortcut(a.X, a.Z) and not insideShortcut(m.X, m.Z) and not insideShortcut(b.X, b.Z) then
					rail(k, a, b, i + (side > 0 and 14 or 0), bend > 0.07)
				end
			end
			-- arrow boards on the outside of real bends
			local curve = Track.curvature(p.s, 60)
			if i % 3 == 0 and math.abs(curve) > 0.0032 then
				local out = curve > 0 and -1 or 1
				local x, y, z, tx, tz = Track.point(p.s, out * (HALF + 5))
				local g = k:group("Arrow", CFrame.lookAt(V(x, y, z), V(x - tx, y, z - tz)) * A(0, out * -0.5, 0))
				g:box(CF(0, 3, 0.5), V(0.8, 8, 0.8), C.DarkRust, M.CorrodedMetal)
				g:box(CF(0, 8, 0), V(8, 6, 0.6), C.DarkSteel, M.Metal)
				-- facing the driver, so a right turn points to the board's own left
				for n = 0, 1 do
					local x0 = (n * 3 - 1.5) * out
					g:box(CF(x0, 9, -0.4) * A(0, 0, out * -0.75), V(3.4, 0.8, 0.3), C.Hot, M.Neon)
					g:box(CF(x0, 7, -0.4) * A(0, 0, out * 0.75), V(3.4, 0.8, 0.3), C.Hot, M.Neon)
				end
			end
		end
	end

	local alley = kit:group("Alley")
	local short = Track.Shortcut
	for i = 1, #short - 1 do
		local p, q = short[i], short[i + 1]
		local flat = { x = p.x, z = p.z, tx = p.tx, tz = p.tz, y = Track.ShortcutHeight }
		local next = { x = q.x, z = q.z, y = Track.ShortcutHeight }
		plate(alley, flat, next, 0, SHORT_HALF * 2 + 2, -0.08 - i % 2 * 0.03, C.Steel, M.DiamondPlate, 4)
	end

	-- glowing launch pads
	local pads = kit:group("LaunchPads")
	for s = Track.PadFrom, Track.PadTo - 12, 18 do
		local x, y, z, tx, tz = Track.point(s, 0)
		local _, y2 = Track.point(s + 6, 0)
		local f = CFrame.lookAt(V(x, y, z), V(x + tx * 6, y2, z + tz * 6))
		for side = -1, 1, 2 do
			for _, x0 in { -12, 0, 12 } do
				pads:box(
					f * CF(x0 + side * 2.6, 0.14, 0) * A(0, side * 0.75, 0), V(1.2, 0.15, 8),
					x0 == 0 and C.Hot or C.Lamp, M.Neon
				)
			end
		end
	end
end

return Roadworks
