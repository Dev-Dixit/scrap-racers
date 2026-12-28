-- The race screen: place, lap, time, nitro, loadout, minimap, countdown and news.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local PartCatalog = require(Shared.PartCatalog)
local Track = require(Shared.Track)
local UI = require(script.Parent.Widgets)

local Hud = {}
local V2, U = Vector2.new, UDim2.new
local make, label = UI.make, UI.label

local e = {} -- elements by name
local MAP = 176
local mapScale, mapX, mapZ

local function buildMap(parent)
	local plate = UI.plate({ Position = U(1, -14, 0, 14), AnchorPoint = V2(1, 0), Size = UDim2.fromOffset(MAP + 20, MAP * 0.72 + 20), Parent = parent })
	plate.BackgroundTransparency = 0.35
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in Track.Main do
		minX, maxX = math.min(minX, p.x), math.max(maxX, p.x)
		minZ, maxZ = math.min(minZ, p.z), math.max(maxZ, p.z)
	end
	mapScale = math.min(MAP / (maxX - minX), MAP * 0.72 / (maxZ - minZ))
	mapX, mapZ = (minX + maxX) / 2, (minZ + maxZ) / 2
	local center = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0.5, 0.5), Parent = plate })
	local function line(ax, az, bx, bz, color, thick)
		local x1, y1, x2, y2 = (ax - mapX) * mapScale, (az - mapZ) * mapScale, (bx - mapX) * mapScale, (bz - mapZ) * mapScale
		make("Frame", {
			AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
			Size = UDim2.fromOffset(math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) + 2, thick),
			Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)), BackgroundColor3 = color, Parent = center,
		})
	end
	for i = 1, #Track.Shortcut - 6, 6 do
		local a, b = Track.Shortcut[i], Track.Shortcut[math.min(i + 6, #Track.Shortcut)]
		line(a.x, a.z, b.x, b.z, UI.Edge, 2)
	end
	for i = 1, Track.Count, 5 do
		local a, b = Track.Main[i], Track.Main[(math.min(i + 5, Track.Count + 1) - 1) % Track.Count + 1]
		if not a.gap then
			line(a.x, a.z, b.x, b.z, UI.Text, 4)
		end
	end
	local s = Track.Main[1]
	line(s.x, s.z - 45, s.x, s.z + 45, UI.Accent, 3)
	e.map = center
	e.dots = {}
end

function Hud.mount(parent)
	local gui, root, scale = UI.screen("Hud", 2)
	e.gui, e.root = gui, root
	gui.Enabled = false

	-- place, lap, time
	local top = UI.plate({ Position = U(0, 14, 0, 14), Size = UDim2.fromOffset(222, 112), Parent = root })
	e.place = label({ Font = UI.Big, TextSize = 74, Position = U(0, 14, 0, 2), Size = UDim2.fromOffset(120, 74), TextColor3 = UI.Gold, Text = "1st", Parent = top })
	e.lap = label({ Font = UI.Big, TextSize = 28, Position = U(0, 130, 0, 14), Size = UDim2.fromOffset(86, 28), Text = "LAP 1/3", Parent = top })
	e.steals = label({ TextSize = 13, Position = U(0, 130, 0, 46), Size = UDim2.fromOffset(86, 18), TextColor3 = UI.Good, Text = "0 stolen", Parent = top })
	e.time = label({ Font = Enum.Font.Code, TextSize = 20, Position = U(0, 16, 0, 80), Size = UDim2.fromOffset(100, 24), Text = "0:00.00", Parent = top })
	e.best = label({ Font = Enum.Font.Code, TextSize = 13, Position = U(0, 118, 0, 80), Size = UDim2.fromOffset(98, 24), TextColor3 = UI.Muted, Text = "", Parent = top })

	e.feed = make("Frame", { BackgroundTransparency = 1, Position = U(0, 14, 0, 138), Size = UDim2.fromOffset(330, 160), Parent = root }, {
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	buildMap(root)

	-- loadout and nitro
	local dock = make("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(0.5, 1), Position = U(0.5, 0, 1, -14), Size = UDim2.fromOffset(344, 112), Parent = root })
	e.dock = dock
	local tank = UI.plate({ Size = U(1, 0, 0, 22), Parent = dock })
	e.nitro = make("Frame", { BackgroundColor3 = UI.Good, Position = U(0, 4, 0, 4), Size = U(0.5, -8, 1, -8), Parent = tank }, { UI.corner(5) })
	e.nitroText = label({ Size = U(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12, Text = "NITRO", TextStrokeTransparency = 0.6, Parent = tank })
	e.slots = {}
	for i, slot in PartCatalog.Slots do
		local plate = UI.plate({ Position = UDim2.fromOffset((i - 1) * 88, 30), Size = UDim2.fromOffset(80, 80), Parent = dock })
		plate.BackgroundTransparency = 0.3
		local name = label({ TextSize = 11, Position = U(0, 0, 1, -18), Size = U(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Muted, Text = slot:upper(), ZIndex = 3, Parent = plate })
		e.slots[slot] = { plate = plate, name = name }
	end

	e.speedBox = make("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(1, 1), Position = U(1, -20, 1, -14), Size = UDim2.fromOffset(190, 96), Parent = root })
	e.speed = label({ Font = UI.Big, TextSize = 84, Size = U(1, -46, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.5, Text = "0", Parent = e.speedBox })
	label({ TextSize = 15, Position = U(1, -40, 1, -36), Size = UDim2.fromOffset(40, 18), TextColor3 = UI.Muted, Text = "MPH", Parent = e.speedBox })

	-- drift charge
	e.charge = UI.plate({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromOffset(150, 14), Visible = false, Parent = root })
	e.chargeFill = make("Frame", { BackgroundColor3 = UI.Gold, Position = U(0, 3, 0, 3), Size = U(0, 0, 1, -6), Parent = e.charge }, { UI.corner(4) })

	e.shout = label({
		Font = UI.Big, TextSize = 120, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(900, 130),
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3, TextTransparency = 1, Text = "", Parent = root,
	})
	e.news = label({
		Font = UI.Big, TextSize = 40, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(800, 46),
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, TextTransparency = 1, Text = "", Parent = root,
	})
	e.keys = UI.plate({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(620, 40), Parent = root })
	e.keysText = label({ TextSize = 16, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = e.keys })
	gui.Parent = parent
	return root, scale
end

local function flash(item, text, color, hold)
	item.Text = text
	item.TextColor3 = color or UI.Text
	item.TextTransparency = 0
	item.TextStrokeTransparency = 0.3
	TweenService:Create(
		item, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, hold or 0.7),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
end
function Hud.shout(text, color, hold)
	flash(e.shout, text, color, hold)
end
function Hud.news(text, color)
	flash(e.news, text, color, 1.5)
end

local order = 0
function Hud.feed(text, color)
	order -= 1 -- newest on top
	local line = label({
		LayoutOrder = order, TextSize = 14, Size = UDim2.fromOffset(330, 22), Text = "  " .. text, TextColor3 = color or UI.Text,
		BackgroundTransparency = 0.45, BackgroundColor3 = UI.Plate, TextTruncate = Enum.TextTruncate.AtEnd, Parent = e.feed,
	})
	UI.corner(5).Parent = line
	task.delay(5, line.Destroy, line)
	local lines = {}
	for _, child in e.feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	if #lines > 5 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
end

function Hud.show(on, roster, myId, touch)
	e.gui.Enabled = on
	if not on then
		return
	end
	e.speedBox.Visible = not touch
	e.keysText.Text = touch and "Hold DRIFT in bends, release for a boost.  Ram rivals to steal parts!"
		or "WASD drive    SPACE drift    SHIFT nitro    R reset    Ram rivals to steal parts!"
	e.loadout = nil
	for _, dot in e.dots do
		dot:Destroy()
	end
	e.dots = {}
	for _, line in e.feed:GetChildren() do
		if line:IsA("TextLabel") then
			line:Destroy()
		end
	end
	for _, car in roster do
		local me = car.id == myId
		local size = me and 12 or 8
		e.dots[car.id] = make("Frame", {
			AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = me and 6 or 5,
			BackgroundColor3 = me and UI.Accent or car.human and UI.Good or UI.Bad, Parent = e.map,
		}, { UI.make("UICorner", { CornerRadius = UDim.new(1, 0) }), UI.stroke(UI.Plate, 1) })
	end
	Hud.race({ place = #roster, lap = 1, time = 0, steals = 0 })
end

function Hud.dot(id, x, z)
	local dot = e.dots[id]
	if dot then
		dot.Position = UDim2.fromOffset((x - mapX) * mapScale, (z - mapZ) * mapScale)
	end
end

function Hud.hint(on)
	e.keys.Visible = on
end

local PLACE = { UI.Gold, Color3.fromRGB(214, 220, 226), Color3.fromRGB(222, 142, 86) }
function Hud.race(info)
	e.place.Text = UI.place(info.place)
	e.place.TextColor3 = PLACE[info.place] or UI.Text
	e.lap.Text = `LAP {math.min(info.lap, Config.Match.Laps)}/{Config.Match.Laps}`
	e.steals.Text = `{info.steals} stolen`
	e.time.Text = info.time > 0 and UI.time(info.time) or "0:00.00"
	e.best.Text = info.best and "BEST " .. UI.time(info.best) or ""
end

function Hud.car(state, stats, speed)
	e.nitro.Size = U(math.clamp(state.nitro / stats.NitroCapacity, 0, 1), -8, 1, -8)
	e.nitro.BackgroundColor3 = state.burning and UI.Accent or UI.Good
	e.nitroText.Text = stats.NitroCapacity > Config.Nitro.Capacity and "BIG NITRO" or "NITRO"
	e.speed.Text = tostring(math.floor(math.abs(speed) * 1.25))
	local drifting = state.drift ~= 0 and state.mode == 0
	e.charge.Visible = drifting
	if drifting then
		local full = state.charge >= Config.Drift.ChargeTime
		e.chargeFill.Size = U(math.clamp(state.charge / Config.Drift.ChargeTime, 0, 1), -6, 1, -6)
		e.chargeFill.BackgroundColor3 = full and UI.Accent or UI.Gold
	end
end

function Hud.loadout(packed)
	if packed == e.loadout then
		return
	end
	e.loadout = packed
	local parts = PartCatalog.unpack(packed)
	for slot, item in e.slots do
		local id = parts[slot]
		if id ~= item.id then
			item.id = id
			if item.icon then
				item.icon:Destroy()
				item.icon = nil
			end
			item.name.Text = id and PartCatalog.Parts[id].Name or slot:upper()
			item.name.TextColor3 = id and UI.Text or UI.Muted
			item.plate.UIStroke.Color = id and UI.Accent or UI.Edge
			if id then
				item.icon = UI.partIcon(id, { Size = U(1, -8, 1, -18), Position = U(0, 4, 0, 2), Parent = item.plate })
			end
		end
	end
end

return Hud
