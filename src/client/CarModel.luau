-- The scrap buggy and its 12 bolt-on parts. Everything is welded to one anchored root, so moving a
-- car is a single CFrame change plus four wheels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Kit = require(Shared.Kit)
local PartCatalog = require(Shared.PartCatalog)
local Toppers = require(script.Parent.Toppers)

local C, M = Kit.Colors, Enum.Material
local V, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, sin, cos = math.pi, math.sin, math.cos

local CarModel = {}
CarModel.__index = CarModel

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end
function CarModel.shopItem(kind, id)
	for _, item in Config.Shop[kind] do
		if item.Id == id then
			return item
		end
	end
	return Config.Shop[kind][1]
end

---------------------------------------------------------------- parts, built around their mount point

local Build = {}

function Build.V8(k)
	k:box(CF(0, 0.7, 0), V(2.6, 1.5, 3.6), C.DarkSteel, M.Metal)
	for s = -1, 1, 2 do
		k:box(CF(s * 1.1, 1.6, 0) * A(0, 0, s * -0.6), V(1.1, 1.1, 3.5), C.Red, M.Metal)
		for i = -1, 1 do
			k:pipe(V(s * 1.6, 1.4, i * 1.1), V(s * 2.5, 2.7, i * 1.1 + 0.8), 0.45, C.PaleRust, M.Metal)
		end
	end
	k:box(CF(0, 2.5, 0), V(1.7, 0.9, 2.6), C.Steel, M.Metal)
	k:box(CF(0, 3.2, -0.3), V(2, 0.7, 2), C.Yellow, M.Metal)
	k:box(CF(0, 3.2, -1.35), V(1.6, 0.45, 0.15), C.Rubber, M.Metal)
end

function Build.Turbine(k)
	k:roll(CF(0, 1.9, 0) * A(0, pi / 2, 0), 4.6, 2.9, C.Steel, M.Metal)
	k:roll(CF(0, 1.9, -2.3) * A(0, pi / 2, 0), 0.7, 3.4, C.Teal, M.Metal)
	k:roll(CF(0, 1.9, -2.6) * A(0, pi / 2, 0), 0.3, 2.7, C.Rubber, M.Metal)
	for i = 0, 3 do
		k:box(CF(0, 1.9, -2.8) * A(0, 0, i * pi / 4), V(2.6, 0.25, 0.12), C.Bone, M.Metal)
	end
	k:roll(CF(0, 1.9, 2.6) * A(0, pi / 2, 0), 1, 2.2, C.DarkRust, M.CorrodedMetal)
	k:roll(CF(0, 1.9, 3.12) * A(0, pi / 2, 0), 0.1, 1.7, C.Cool, M.Neon)
	k:box(CF(0, 0.4, 0), V(1.6, 0.9, 3), C.DarkSteel, M.Metal)
end

function Build.Rocket(k)
	k:roll(CF(0, 2.1, 0.2) * A(0, pi / 2, 0), 5.4, 2.3, C.Red, M.Metal)
	k:ball(CF(0, 2.1, -2.5), 2.3, C.Bone, M.Metal)
	k:roll(CF(0, 2.1, -1) * A(0, pi / 2, 0), 0.6, 2.4, C.Bone, M.Metal)
	k:roll(CF(0, 2.1, 3.3) * A(0, pi / 2, 0), 1, 1.8, C.DarkSteel, M.Metal)
	k:roll(CF(0, 2.1, 3.82) * A(0, pi / 2, 0), 0.1, 1.4, C.Hot, M.Neon)
	for i = 0, 2 do
		k:wedge(CF(0, 2.1, 2) * A(0, 0, i * 2 * pi / 3) * CF(0, 1.7, 0), V(0.25, 1.6, 2), C.Yellow, M.Metal)
	end
	k:box(CF(0, 0.5, 0), V(1.4, 1.2, 2.6), C.DarkSteel, M.Metal)
end

function Build.RamPlate(k)
	k:box(CF(0, 0.2, 0) * A(0.12, 0, 0), V(8, 2.6, 0.6), C.Steel, M.DiamondPlate)
	for i = -2, 2 do
		k:wedge(CF(i * 1.7, 0.2, -0.9), V(0.8, 1.4, 1.5), C.DarkSteel, M.Metal)
	end
	for s = -1, 1, 2 do
		k:beam(V(s * 2, 0, 0), V(s * 2, 0.2, 2.4), 0.5, C.DarkRust, M.Metal)
	end
	k:box(CF(0, 1.7, 0.2), V(8.2, 0.4, 0.8), C.Yellow, M.Metal)
end

function Build.Plough(k)
	for s = -1, 1, 2 do
		k:box(CF(s * 2.2, -0.1, -0.6) * A(-0.25, s * -0.5, 0), V(5, 2.8, 0.5), C.Yellow, M.CorrodedMetal)
		k:box(CF(s * 2.3, -1.2, -1) * A(-0.25, s * -0.5, 0), V(5.1, 0.5, 0.7), C.DarkSteel, M.Metal)
		k:beam(V(s * 1.8, 0, -0.4), V(s * 1.6, 0.3, 2.4), 0.5, C.DarkRust, M.Metal)
	end
	k:box(CF(0, 0, -1.8), V(0.7, 3, 0.7), C.DarkRust, M.Metal)
end

function Build.Saw(k)
	local spin = k:group("Spin", CF(0, 0.4, -1.4))
	spin.parent.PrimaryPart = spin:cyl(CF(), 0.3, 5.4, C.Steel, M.Metal)
	for i = 0, 11 do
		spin:wedge(A(0, i * pi / 6, 0) * CF(0, 0, -2.9), V(0.3, 0.3, 1), C.Bone, M.Metal)
	end
	spin:cyl(CF(0, 0.1, 0), 0.4, 1.7, C.Red, M.Metal)
	for s = -1, 1, 2 do
		k:beam(V(s * 1.6, 0.9, 2.4), V(s * 0.3, 0.9, -1.4), 0.5, C.Yellow, M.Metal)
	end
	k:cyl(CF(0, 0.9, -1.4), 0.8, 1, C.DarkSteel, M.Metal)
end

function Build.Armour(k)
	k:box(CF(0, 0.6, 1.4) * A(-0.12, 0, 0), V(6.6, 2.8, 0.5), C.DarkSteel, M.DiamondPlate)
	for s = -1, 1, 2 do
		k:box(CF(s * 3.3, 0.7, -5) * A(0, 0, s * 0.1), V(0.4, 1.9, 5), C.Steel, M.DiamondPlate)
		k:box(CF(s * 3.35, 1.2, -5) * A(0, 0, s * 0.1), V(0.5, 0.4, 5.1), C.Rust, M.CorrodedMetal)
		k:box(CF(s * 2, 0.7, 1.75) * A(-0.12, 0, 0), V(0.5, 2.9, 0.3), C.Rust, M.CorrodedMetal)
	end
end

function Build.NitroTank(k)
	for s = -1, 1, 2 do
		k:roll(CF(s * 1.1, 1.1, 0) * A(0, pi / 2, 0) * A(0, 0, 0.12), 3.6, 1.8, C.Teal, M.Metal)
		k:ball(CF(s * 1.1, 1.3, -1.8), 1.7, C.Teal, M.Metal)
		k:roll(CF(s * 1.1, 1.1, 0.3) * A(0, pi / 2, 0), 0.5, 1.95, C.Cool, M.Neon)
		k:pipe(V(s * 1.1, 1, 1.8), V(0, 0.2, 2.2), 0.35, C.PaleRust, M.Metal)
	end
	k:box(CF(0, 0.2, 0), V(3.6, 0.4, 2.6), C.DarkSteel, M.Metal)
end

function Build.Magnet(k)
	k:pipe(V(0, 0, 0), V(0, 3.4, 0.4), 0.6, C.DarkSteel, M.Metal)
	for i = 0, 6 do
		local a = pi * i / 6
		k:box(CF(cos(a) * 1.4, 4.6 - sin(a) * 1.4, 0.4) * A(0, 0, -a), V(1, 0.95, 1), C.Red, M.Metal)
	end
	for s = -1, 1, 2 do
		k:box(CF(s * 1.4, 5.2, 0.4), V(1, 0.9, 1), C.Red, M.Metal)
		k:box(CF(s * 1.4, 6, 0.4), V(1.02, 0.8, 1.02), C.Bone, M.Metal)
	end
	k:box(CF(0, 6, 0.4), V(1.6, 0.14, 0.14), C.Cool, M.Neon)
end

local WHEEL = {
	Plain = { width = 1.3, size = 3, hub = C.Rust },
	OffRoad = { width = 1.9, size = 3.7, hub = C.Yellow },
	Slick = { width = 2.3, size = 3.1, hub = C.Bone },
	Spiked = { width = 1.5, size = 3.1, hub = C.Steel },
}

-- side: 1 for right wheels, -1 for left; returns the part the wheel turns around
local function buildWheel(k, kind, side)
	local w = WHEEL[kind]
	local core = k:roll(CF(), w.width, w.size, C.Rubber, M.Rubber)
	k:roll(CF(side * 0.08, 0, 0), w.width, w.size * 0.56, w.hub, M.Metal)
	for i = 0, 1 do
		k:box(CF(side * (w.width / 2 + 0.1), 0, 0) * A(i * pi / 2, 0, 0), V(0.14, w.size * 0.5, 0.35), C.DarkSteel, M.Metal)
	end
	if kind == "OffRoad" then
		for i = 0, 7 do
			k:box(A(i * pi / 4, 0, 0) * CF(0, w.size / 2, 0), V(w.width + 0.1, 0.4, 0.55), C.Rubber, M.Rubber)
		end
	elseif kind == "Spiked" then
		for i = 0, 4 do
			k:wedge(
				A(i * 2 * pi / 5, 0, 0) * CF(side * (w.width / 2 + 0.4), 0.8, 0) * A(0, side * -pi / 2, 0),
				V(0.4, 0.4, 0.9), C.Bone, M.Metal
			)
		end
	elseif kind == "Slick" then
		k:roll(CF(side * 0.04, 0, 0), w.width, w.size * 0.8, C.Red, M.Metal)
		k:roll(CF(side * 0.07, 0, 0), w.width, w.size * 0.72, C.Rubber, M.Rubber)
	end
	return core
end

function Build.OffRoad(k)
	buildWheel(k, "OffRoad", 1)
end
function Build.Slick(k)
	buildWheel(k, "Slick", 1)
end
function Build.Spiked(k)
	buildWheel(k, "Spiked", 1)
end
CarModel.Build = Build

-- one loose part, for pickups, icons and flying debris
function CarModel.part(id, parent, at)
	local model = Instance.new("Model")
	model.Name = id
	Build[id](Kit.new(model, (at or CF()) * (PartCatalog.Parts[id].Slot == "Wheels" and CF() or CF(0, -1.4, 0))))
	model.Parent = parent
	return model
end

-- a roof ornament on its own, for the shop
function CarModel.topper(id, parent, at)
	local model = Instance.new("Model")
	model.Name = id
	Toppers[id](Kit.new(model, at))
	model.Parent = parent
	return model
end

---------------------------------------------------------------- the car

local ROOF = CF(0, 6.05, 0.5)
local MOUNT = { Engine = CF(0, 2.6, 4), Front = CF(0, 2, -8), Back = CF(0, 3.2, 7) }
local AXLES = { { -3.5, -4.7 }, { 3.5, -4.7 }, { -3.5, 4.9 }, { 3.5, 4.9 } }

-- second: the other colour of two-tone paint
local function buildBody(k, paint, material, second, glow)
	local dark = second or paint:Lerp(C.DarkRust, 0.45)
	k:box(CF(0, 1.7, 0), V(4.4, 0.7, 13.6), C.DarkSteel, M.Metal)
	k:box(CF(0, 2.5, 0.2), V(5, 1.1, 6), paint, material)
	k:wedge(CF(0, 2.6, -5), V(3.8, 1.3, 4.6), paint, material)
	k:box(CF(0, 2.2, -5), V(3.8, 0.5, 4.6), dark, material)
	k:box(CF(0, 3.32, -3.5) * A(0.27, 0, 0), V(0.9, 0.12, 3), second or C.Bone, glow and M.Neon or M.Metal) -- racing stripe
	k:box(CF(0, 2.3, 5), V(3.4, 0.6, 4.6), dark, material)
	for s = -1, 1, 2 do
		k:box(CF(s * 2.6, 2.7, 0.4), V(0.5, 1.3, 5), dark, glow and M.Neon or M.CorrodedMetal)
		k:pipe(V(s * 2.2, 3, -2.2), V(s * 1.8, 5.7, -0.8), 0.38, C.Steel, M.Metal) -- roll cage
		k:pipe(V(s * 1.8, 5.7, -0.8), V(s * 1.8, 5.7, 1.8), 0.38, C.Steel, M.Metal)
		k:pipe(V(s * 1.8, 5.7, 1.8), V(s * 2, 2.8, 3.4), 0.38, C.Steel, M.Metal)
		k:ball(CF(s * 1.5, 3, -7), 1.2, C.Steel, M.Metal)
		k:ball(CF(s * 1.5, 3, -7.25), 1, C.Lamp, M.Neon)
		k:box(CF(s * 1.5, 2.5, 7.3), V(1, 0.4, 0.2), C.Hot, M.Neon)
		for _, z in { -4.7, 4.9 } do
			k:pipe(V(s * 1.6, 2, z), V(s * 3.2, 1.6, z), 0.45, C.Steel, M.Metal) -- suspension
			k:pipe(V(s * 1.7, 3, z + 0.6), V(s * 2.9, 1.7, z), 0.5, C.Yellow, M.Metal)
		end
	end
	k:pipe(V(-1.8, 5.7, -0.8), V(1.8, 5.7, -0.8), 0.38, C.Steel, M.Metal)
	k:pipe(V(-1.8, 5.7, 1.8), V(1.8, 5.7, 1.8), 0.38, C.Steel, M.Metal)
	k:box(CF(0, 5.95, 0.5), V(3.3, 0.2, 2.4), second or paint, material)
	k:box(CF(0, 3.7, 1.7) * A(-0.15, 0, 0), V(2.4, 2.2, 0.5), C.DarkRust, M.Fabric)
	-- driver: goggles, scarf and all
	k:box(CF(0, 3.7, 0.8), V(1.6, 1.4, 1), C.Teal, M.Fabric)
	k:box(CF(0, 4.35, 0.75), V(1.2, 0.35, 1.05), C.Red, M.Fabric)
	k:ball(CF(0, 4.95, 0.7), 1.35, paint:Lerp(C.Bone, 0.5), M.SmoothPlastic)
	k:box(CF(0, 5, 0.1), V(1.1, 0.4, 0.3), C.Cool, M.Neon)
	k:pipe(V(-0.7, 4, 0.5), V(-0.4, 3.7, -0.9), 0.35, C.Teal, M.Fabric)
	k:pipe(V(0.7, 4, 0.5), V(0.4, 3.7, -0.9), 0.35, C.Teal, M.Fabric)
	k:cyl(CF(0, 3.6, -1) * A(-1.1, 0, 0), 0.2, 1.4, C.Rubber, M.Metal)
end

local function weldAll(self, model, hub)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= hub then
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = hub, part
			weld.C0 = hub.CFrame:Inverse() * part.CFrame
			weld.Parent = part
			part.Massless = true
			part.Anchored = false
		end
	end
	return self
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for key, value in props do
		e[key] = value
	end
	e.Parent = parent
	return e
end
CarModel.emitter = emitter

-- look: { paint = id, trail = id, topper = id? }
function CarModel.new(parent, look)
	local self = setmetatable({ loadout = -1, groups = {}, wheels = {}, spin = 0, steer = 0, sawAngle = 0 }, CarModel)
	local model = Instance.new("Model")
	model.Name = "Car"
	self.model = model
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = V(1, 1, 1)
	root.Transparency = 1
	root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = false, false, false, false
	root.Anchored = true
	root.Parent = model
	model.PrimaryPart = root
	self.root = root
	local paint = CarModel.shopItem("Paint", look.paint)
	local body = Kit.new(model):group("Body")
	buildBody(body, rgb(paint.Color), paint.Shiny and M.Foil or M.Metal, paint.Second and rgb(paint.Second), paint.Glow)
	if look.topper and Toppers[look.topper] then
		Toppers[look.topper](body:group("Topper", ROOF))
	end
	weldAll(self, body.parent, root)
	model.Parent = parent
	return self
end

function CarModel:addEffects(look)
	local trail = rgb(CarModel.shopItem("Trail", look.trail).Color)
	local function at(x, y, z)
		local a = Instance.new("Attachment")
		a.Position = V(x, y, z)
		a.Parent = self.root
		return a
	end
	local smoke, fire, spark =
		"rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds",
		"rbxasset://textures/particles/sparkles_main.dds"
	local fx = { dust = {}, flame = {}, sparks = {} }
	for s = -1, 1, 2 do
		table.insert(fx.dust, emitter(at(s * 3.5, 0.4, 5.6), {
			Texture = smoke, Color = ColorSequence.new(trail), LightEmission = look.trail == "None" and 0 or 0.35,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 7) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(30, 30),
			RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360), Rate = 30, Acceleration = V(0, 3, 0),
		}))
		table.insert(fx.sparks, emitter(at(s * 3.5, 0.3, 5), {
			Texture = spark, LightEmission = 1, Color = ColorSequence.new(C.Lamp, C.Hot),
			Size = NumberSequence.new(0.7, 0), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(12, 26),
			SpreadAngle = Vector2.new(40, 25), Rate = 55, Acceleration = V(0, -40, 0),
			EmissionDirection = Enum.NormalId.Back,
		}))
		table.insert(fx.flame, emitter(at(s * 1.1, 2.6, 7.4), {
			Texture = fire, LightEmission = 1, Color = ColorSequence.new(C.Cool, C.Hot),
			Size = NumberSequence.new(2.4, 0.3), Lifetime = NumberRange.new(0.12, 0.25), Speed = NumberRange.new(22, 34),
			SpreadAngle = Vector2.new(6, 6), Rate = 90, EmissionDirection = Enum.NormalId.Back, LockedToPart = true,
		}))
	end
	fx.burst = emitter(at(0, 3, 0), {
		Texture = spark, LightEmission = 1, Color = ColorSequence.new(C.Bone, C.Hot), Size = NumberSequence.new(1.6, 0),
		Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(24, 48), SpreadAngle = Vector2.new(180, 180),
		Acceleration = V(0, -60, 0),
	})
	self.fx = fx
end

-- Finish effects. Everything a style needs besides the item's two colours.
local STYLE = {
	Shower = { -- thrown up, floats down
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Size = NumberSequence.new(1.1, 0.7), Lifetime = NumberRange.new(1.6, 2.8),
		Speed = NumberRange.new(28, 46), SpreadAngle = Vector2.new(35, 35), Acceleration = V(0, -26, 0), Drag = 1, LightEmission = 0.4, amount = 90,
	},
	Burst = { -- a ball of sparks
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Size = NumberSequence.new(1.5, 0), Lifetime = NumberRange.new(0.6, 1.3),
		Speed = NumberRange.new(30, 62), SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -45, 0), LightEmission = 1, amount = 110,
	},
	Cloud = { -- billows
		Texture = "rbxasset://textures/particles/smoke_main.dds", Size = NumberSequence.new(4, 13), Lifetime = NumberRange.new(1.2, 2.2),
		Speed = NumberRange.new(8, 22), SpreadAngle = Vector2.new(70, 70), Acceleration = V(0, 7, 0), LightEmission = 0.35, amount = 36,
	},
}
function CarModel:celebrate(id)
	local item = id and id ~= "None" and CarModel.shopItem("Finish", id)
	if not item or not item.Style then
		return
	end
	local style = STYLE[item.Style]
	local at = Instance.new("Attachment")
	at.Position = V(0, 7, 0)
	at.Parent = self.root
	local props = { Color = ColorSequence.new(rgb(item.Color), rgb(item.Second)), Transparency = NumberSequence.new(0.1, 1), Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Top }
	for key, value in style do
		if key ~= "amount" then
			props[key] = value
		end
	end
	local party = emitter(at, props)
	for i = 0, 2 do
		task.delay(i * 0.45, function()
			if party.Parent then
				party:Emit(style.amount)
			end
		end)
	end
end

function CarModel:setEffect(name, on)
	if self.fx then
		for _, e in self.fx[name] do
			e.Enabled = on
		end
	end
end

function CarModel:nameTag(text, color)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 22)
	gui.StudsOffset = V(0, 9.5, 0)
	gui.MaxDistance = 260
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 15
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	gui.Parent = self.root
end

function CarModel:setLoadout(packed)
	if packed == self.loadout then
		return
	end
	local old, new = PartCatalog.unpack(math.max(self.loadout, 0)), PartCatalog.unpack(packed)
	local first = self.loadout < 0
	self.loadout = packed
	for _, slot in PartCatalog.Slots do
		if first or old[slot] ~= new[slot] then
			if self.groups[slot] then
				self.groups[slot]:Destroy()
				self.groups[slot] = nil
			end
			if slot == "Front" then
				self.sawWeld = nil
			end
			if slot == "Wheels" then
				self:_wheels(new.Wheels or "Plain")
			elseif new[slot] then
				local k = Kit.new(self.model, self.root.CFrame):group(slot, MOUNT[slot])
				Build[new[slot]](k)
				self.groups[slot] = k.parent
				if new[slot] == "Saw" then
					local spin = k.parent.Spin
					local hub = spin.PrimaryPart
					weldAll(self, spin, hub)
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1 = self.root, hub
					weld.C0 = self.root.CFrame:Inverse() * hub.CFrame
					weld.Parent = hub
					hub.Anchored = false
					hub.Massless = true
					self.sawWeld, self.sawRest = weld, weld.C0
					for _, part in k.parent:GetChildren() do
						if part:IsA("BasePart") then
							local w = Instance.new("Weld")
							w.Part0, w.Part1 = self.root, part
							w.C0 = self.root.CFrame:Inverse() * part.CFrame
							w.Parent = part
							part.Anchored, part.Massless = false, true
						end
					end
				else
					weldAll(self, k.parent, self.root)
				end
			end
		end
	end
end

function CarModel:_wheels(kind)
	local group = Kit.new(self.model, self.root.CFrame):group("Wheels")
	self.groups.Wheels = group.parent
	self.wheels = {}
	for i, at in AXLES do
		local rest = CF(at[1], WHEEL[kind].size / 2, at[2])
		local k = group:group("Wheel" .. i, rest)
		local hub = buildWheel(k, kind, at[1] > 0 and 1 or -1)
		weldAll(self, k.parent, hub)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = self.root, hub
		weld.C0 = rest
		weld.Parent = hub
		hub.Anchored = false
		hub.Massless = true
		self.wheels[i] = { weld = weld, rest = rest, front = i <= 2 }
	end
	self.radius = WHEEL[kind].size / 2
end

-- frame: where the wheels touch the ground; speed in studs per second; steer -1..1, right positive
function CarModel:pose(frame, speed, steer, dt)
	self.root.CFrame = frame
	self.spin = (self.spin - speed / self.radius * dt) % (2 * pi)
	self.steer += (steer - self.steer) * math.min(1, 12 * dt)
	for _, w in self.wheels do
		w.weld.C0 = w.rest * A(0, w.front and -self.steer * 0.45 or 0, 0) * A(self.spin, 0, 0)
	end
	if self.sawWeld then
		self.sawAngle = (self.sawAngle + 22 * dt) % (2 * pi)
		self.sawWeld.C0 = self.sawRest * A(self.sawAngle, 0, 0) -- the hub is a cylinder, so x is its axis
	end
end

function CarModel:destroy()
	self.model:Destroy()
end

return CarModel
