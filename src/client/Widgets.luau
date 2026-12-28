-- Small helpers so every screen shares one look: dark metal plates, warm edges, chunky type.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(ReplicatedStorage.Shared.Kit)
local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)
local CarModel = require(script.Parent.CarModel)

local UI = {}

UI.Plate = Color3.fromRGB(32, 26, 27)
UI.Raised = Color3.fromRGB(58, 45, 42)
UI.Edge = Color3.fromRGB(150, 84, 46)
UI.Text = Color3.fromRGB(244, 230, 206)
UI.Muted = Color3.fromRGB(186, 164, 142)
UI.Accent = Color3.fromRGB(255, 138, 48)
UI.Good = Color3.fromRGB(96, 222, 196)
UI.Bad = Color3.fromRGB(240, 88, 66)
UI.Gold = Color3.fromRGB(255, 200, 84)
UI.Big = Enum.Font.Bangers
UI.Body = Enum.Font.GothamBold

function UI.make(class, props, children)
	local item = Instance.new(class)
	if item:IsA("GuiObject") then
		item.BorderSizePixel = 0
	end
	if item:IsA("TextLabel") or item:IsA("TextButton") then
		item.Font = UI.Body
		item.TextColor3 = UI.Text
		item.TextSize = 16
	end
	for key, value in props do
		if key ~= "Parent" then
			item[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = item
	end
	if props.Parent then
		item.Parent = props.Parent
	end
	return item
end

function UI.corner(radius)
	return UI.make("UICorner", { CornerRadius = UDim.new(0, radius) })
end
function UI.stroke(color, thickness)
	return UI.make("UIStroke", {
		Color = color or UI.Edge, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UI.plate(props, children)
	local frame = UI.make("Frame", { BackgroundColor3 = UI.Plate, BackgroundTransparency = 0.12 }, children)
	UI.corner(8).Parent = frame
	UI.stroke().Parent = frame
	for key, value in props do
		frame[key] = value
	end
	return frame
end

function UI.label(props)
	local base = { BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left }
	for key, value in props do
		base[key] = value
	end
	return UI.make("TextLabel", base)
end

function UI.button(props, onPress)
	local base = { BackgroundColor3 = UI.Raised, AutoButtonColor = true, Text = "" }
	for key, value in props do
		base[key] = value
	end
	local button = UI.make("TextButton", base, { UI.corner(8) })
	if onPress then
		button.Activated:Connect(onPress)
	end
	return button
end

-- A picture of a car part, drawn from the real 3D model.
function UI.partIcon(id, props)
	local view = UI.make("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 150, 140), LightColor = Color3.fromRGB(255, 226, 190),
		LightDirection = Vector3.new(-1, -1.4, 0.8),
	})
	CarModel.part(id, view)
	local slot = PartCatalog.Parts[id].Slot
	local far = slot == "Wheels" and 5.5 or slot == "Front" and 10.5 or id == "Armour" and 12 or 9
	local look = slot == "Wheels" and Vector3.new(0, 0, 0) or Vector3.new(0, id == "Magnet" and 2 or 0.2, id == "Armour" and -2 or 0)
	local from = slot == "Wheels" and Vector3.new(0.85, 0.3, -0.5) or Vector3.new(0.7, 0.55, -0.8)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 45
	camera.CFrame = CFrame.lookAt(look + from.Unit * far, look)
	camera.Parent = view
	view.CurrentCamera = camera
	for key, value in props or {} do
		view[key] = value
	end
	return view
end

-- A picture of a roof ornament.
function UI.topperIcon(id, props)
	local view = UI.make("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 150, 140), LightColor = Color3.fromRGB(255, 226, 190),
		LightDirection = Vector3.new(-1, -1.4, 0.8),
	})
	CarModel.topper(id, view)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 45
	camera.CFrame = CFrame.lookAt(Vector3.new(3.4, 3.4, -4.6), Vector3.new(0, 1.4, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	for key, value in props do
		view[key] = value
	end
	return view
end

-- Scales a whole ScreenGui so it reads well on phones and on large monitors.
function UI.screen(name, order)
	local gui = UI.make("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order or 0, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local scale = UI.make("UIScale", { Name = "Fit" })
	-- scale from a frame that covers the screen, so corners stay in the corners
	local root = UI.make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui }, { scale })
	return gui, root, scale
end

-- Usable size of a screen, without the top bar and phone notches.
function UI.screenSize(gui)
	return gui.AbsoluteSize
end

-- Phones get a compact layout on a small canvas (at least 820 x 380), so text stays readable.
-- Returns true for the compact one.
function UI.fit(root, scale, size)
	local compact = size.Y < 520
	local s
	if compact then
		s = math.clamp(math.min(size.X / 820, size.Y / 380), 0.6, 1.4)
	else
		s = math.clamp(math.min(size.X / 1180, size.Y / 640), 0.7, 1.6)
	end
	scale.Scale = s
	root.Size = UDim2.fromScale(1 / s, 1 / s)
	return compact
end

function UI.time(t)
	if not t or t <= 0 then
		return "--:--.--"
	end
	return string.format("%d:%05.2f", t // 60, t % 60)
end

local SUFFIX = { "st", "nd", "rd" }
function UI.place(n)
	return n .. (SUFFIX[n] or "th")
end

UI.Colors = Kit.Colors
return UI
