-- Scrap crates and knocked-off parts lying on the track, plus parts flying through the air.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Kit = require(Shared.Kit)
local Track = require(Shared.Track)
local CarModel = require(script.Parent.CarModel)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles

local Pickups = {}
local items, debris = {}, {}
local folder
local clock = 0

local function pivot(model)
	model.PrimaryPart = model:FindFirstChildWhichIsA("BasePart", true)
	return model
end

local function crate()
	local model = Instance.new("Model")
	model.Name = "Scrap"
	local k = Kit.new(model)
	k:box(CF(), V(3, 3, 3), C.Rust, M.CorrodedMetal)
	for i = 0, 2 do
		local turn = i == 0 and CF() or i == 1 and A(math.pi / 2, 0, 0) or A(0, 0, math.pi / 2)
		k:box(turn, V(3.3, 0.6, 3.3), C.Yellow, M.Metal)
	end
	k:ball(CF(), 3.7, C.Lamp, M.Neon).Transparency = 0.75
	return pivot(model)
end

local function halo(k, y, color)
	k:cyl(CF(0, 0.15, 0), 0.2, 7, color, M.Neon).Transparency = 0.45
	k:cyl(CF(0, y, 0), y * 2, 2.6, color, M.Neon).Transparency = 0.86
end

function Pickups.start(parent)
	Pickups.clear()
	folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = parent
	for id, spot in Track.Spots do -- the server numbers them in the same order
		local model = crate()
		model.Parent = folder
		items[id] = { model = model, at = V(spot.x, spot.y + Config.Pickups.Height, spot.z), on = true, turn = id }
	end
end

function Pickups.clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(items)
	table.clear(debris)
end

function Pickups.drop(event)
	if not folder then
		return
	end
	local model = Instance.new("Model")
	local inner = CarModel.part(event.part, model)
	pivot(model)
	local base = Instance.new("Model")
	halo(Kit.new(base, CF(event.x, event.y, event.z)), 7, C.Cool)
	base.Parent = folder
	model.Parent = folder
	inner.Name = "Part"
	items[event.id] = { model = model, base = base, at = V(event.x, event.y + Config.Pickups.Height, event.z), on = true, turn = 0, shownAt = clock + 0.7 }
end

function Pickups.taken(id)
	local item = items[id]
	if not item then
		return
	end
	if item.base then
		item.model:Destroy()
		item.base:Destroy()
		items[id] = nil
	else
		item.on = false
		item.model.Parent = nil
	end
end

function Pickups.back(id)
	local item = items[id]
	if item and folder then
		item.on = true
		item.model.Parent = folder
	end
end

-- a part tears loose and tumbles away
function Pickups.fling(id, from, velocity)
	if not folder then
		return
	end
	local model = pivot(CarModel.part(id, folder, CF(from)))
	table.insert(debris, {
		model = model, pos = from, vel = velocity * 0.7 + V(math.random(-18, 18), 38, math.random(-18, 18)), left = 1.1, turn = 0, floor = from.Y - 1,
	})
end

function Pickups.update(dt, eye)
	clock += dt
	for _, item in items do
		if item.on then
			local far = (item.at - eye).Magnitude
			if far < 380 or not item.placed then
				item.placed = true
				local show = item.shownAt and math.clamp((clock - item.shownAt) * 5, 0, 1) or 1
				local bob = math.sin(clock * 2.6 + item.turn) * 0.5
				item.model:PivotTo(CF(item.at + V(0, bob - (1 - show) * 30, 0)) * A(0.35, clock * 1.8 + item.turn, 0))
			end
		end
	end
	for i = #debris, 1, -1 do
		local d = debris[i]
		d.left -= dt
		if d.left <= 0 then
			d.model:Destroy()
			table.remove(debris, i)
		else
			d.vel -= V(0, 90 * dt, 0)
			d.pos += d.vel * dt
			if d.pos.Y < d.floor and d.vel.Y < 0 then
				d.vel = V(d.vel.X * 0.6, -d.vel.Y * 0.45, d.vel.Z * 0.6)
			end
			d.turn += dt * 11
			d.model:PivotTo(CF(d.pos) * A(d.turn, d.turn * 0.6, 0))
		end
	end
end

return Pickups
