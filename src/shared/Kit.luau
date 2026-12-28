-- The part toolkit. Everything you can see, from cars to cliffs' junk, is made of these few shapes.
-- A kit remembers a parent and an origin; positions given to it are relative to that origin.

local Kit = {}
Kit.__index = Kit

local M = Enum.Material

-- One palette for the whole game keeps the canyon looking like one place.
Kit.Colors = {
	Rust = Color3.fromRGB(150, 74, 40),
	DarkRust = Color3.fromRGB(98, 52, 36),
	PaleRust = Color3.fromRGB(186, 112, 70),
	Steel = Color3.fromRGB(122, 120, 118),
	DarkSteel = Color3.fromRGB(62, 60, 64),
	Rubber = Color3.fromRGB(34, 32, 34),
	Teal = Color3.fromRGB(46, 128, 126),
	FadedTeal = Color3.fromRGB(104, 150, 142),
	Yellow = Color3.fromRGB(222, 164, 48),
	Red = Color3.fromRGB(168, 48, 36),
	Bone = Color3.fromRGB(226, 212, 184),
	Wood = Color3.fromRGB(124, 88, 58),
	OldWood = Color3.fromRGB(150, 124, 98),
	Concrete = Color3.fromRGB(158, 144, 130),
	Cactus = Color3.fromRGB(84, 112, 62),
	DryBush = Color3.fromRGB(158, 122, 70),
	Sandstone = Color3.fromRGB(196, 116, 72),
	RedRock = Color3.fromRGB(158, 80, 52),
	Asphalt = Color3.fromRGB(88, 76, 70),
	Sand = Color3.fromRGB(216, 158, 108),
	Lamp = Color3.fromRGB(255, 190, 104),
	Hot = Color3.fromRGB(255, 104, 44),
	Cool = Color3.fromRGB(96, 232, 216),
}

function Kit.new(parent, origin)
	return setmetatable({ parent = parent, origin = origin or CFrame.new(), count = 0 }, Kit)
end

-- A new kit inside its own Model, with its origin moved by `offset`.
function Kit:group(name, offset)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.parent
	return Kit.new(model, offset and self.origin * offset or self.origin)
end

function Kit:_finish(part, cf, size, color, material)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = self.origin * cf
	part.Color = color
	part.Material = material or M.Metal
	-- small trinkets do not need shadows; phones thank us for it
	part.CastShadow = math.max(size.X, size.Y, size.Z) > 5 and material ~= M.Neon
	part.Parent = self.parent
	self.count += 1
	return part
end

function Kit:box(cf, size, color, material)
	return self:_finish(Instance.new("Part"), cf, size, color, material)
end

function Kit:wedge(cf, size, color, material)
	return self:_finish(Instance.new("WedgePart"), cf, size, color, material)
end

-- upright cylinder
function Kit:cyl(cf, height, diameter, color, material)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return self:_finish(
		part, cf * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(height, diameter, diameter), color, material
	)
end

-- cylinder lying along x, like a wheel on an axle
function Kit:roll(cf, width, diameter, color, material)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	return self:_finish(part, cf, Vector3.new(width, diameter, diameter), color, material)
end

function Kit:ball(cf, diameter, color, material)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	return self:_finish(part, cf, Vector3.new(diameter, diameter, diameter), color, material)
end

-- a beam between two points
function Kit:beam(a, b, thick, color, material)
	local length = (b - a).Magnitude
	local up = math.abs((b - a).Unit.Y) > 0.99 and Vector3.new(1, 0, 0) or Vector3.new(0, 1, 0)
	return self:box(CFrame.lookAt((a + b) / 2, b, up), Vector3.new(thick, thick, length), color, material)
end

-- a round pipe between two points
function Kit:pipe(a, b, thick, color, material)
	local length = (b - a).Magnitude
	local up = math.abs((b - a).Unit.Y) > 0.99 and Vector3.new(1, 0, 0) or Vector3.new(0, 1, 0)
	return self:roll(
		CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.pi / 2, 0), length, thick, color, material
	)
end

function Kit:text(part, face, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence = 0.6
	gui.MaxDistance = 700
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.Font = Enum.Font.Bangers
	label.Parent = gui
	gui.Parent = part
	return part
end

function Kit:light(part, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = part
	return part
end

return Kit
