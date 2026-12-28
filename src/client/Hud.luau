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
local actions -- { watch = fn(by), leave = fn(), skip = fn() }
local watched
local MAP = 176
local mapScale, mapX, mapZ
local feedLines = 5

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
	e.mapPlate, e.mapFit = plate, make("UIScale", { Parent = plate })
	e.dots = {}
end

function Hud.mount(parent, handlers)
	actions = handlers
	local gui, root, scale = UI.screen("Hud", 2)
	e.gui, e.root = gui, root
	gui.Enabled = false

	-- place, lap, time
	local top = UI.plate({ Position = U(0, 14, 0, 14), Size = UDim2.fromOffset(222, 112), Parent = root })
	e.place = label({ Font = UI.Big, TextSize = 74, Position = U(0, 14, 0, 2), Size = UDim2.fromOffset(120, 74), TextColor3 = UI.Gold, Text = "1st", Parent = top })
	e.lap = label({ Font = UI.Big, TextSize = 28, Position = U(0, 130, 0, 14), Size = UDim2.fromOffset(86, 28), Text = "LAP 1/3", Parent = top })
	e.steals = label({ TextSize = 14, Position = U(0, 130, 0, 46), Size = UDim2.fromOffset(86, 18), TextColor3 = UI.Good, Text = "0 stolen", Parent = top })
	e.time = label({ Font = Enum.Font.Code, TextSize = 20, Position = U(0, 16, 0, 80), Size = UDim2.fromOffset(100, 24), Text = "0:00.00", Parent = top })
	e.best = label({ Font = Enum.Font.Code, TextSize = 14, Position = U(0, 112, 0, 80), Size = UDim2.fromOffset(108, 24), TextColor3 = UI.Muted, Text = "", Parent = top })

	e.feed = make("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(1, 0), Position = U(1, -14, 0, 172), Size = UDim2.fromOffset(300, 128), Parent = root }, {
		make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	buildMap(root)

	-- loadout and nitro
	local dock = make("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(0.5, 1), Position = U(0.5, 0, 1, -14), Size = UDim2.fromOffset(344, 112), Parent = root })
	e.dock = dock
	local tank = UI.plate({ Size = U(1, 0, 0, 24), Parent = dock })
	e.nitro = make("Frame", { BackgroundColor3 = UI.Good, Position = U(0, 4, 0, 4), Size = U(0.5, -8, 1, -8), Parent = tank }, { UI.corner(5) })
	e.nitroText = label({ Size = U(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Text = "NITRO", TextStrokeTransparency = 0.6, Parent = tank })
	e.slots = {}
	for i, slot in PartCatalog.Slots do
		local plate = UI.plate({ Position = UDim2.fromOffset((i - 1) * 88, 30), Size = UDim2.fromOffset(80, 80), Parent = dock })
		plate.BackgroundTransparency = 0.3
		local name = label({ TextSize = 14, Position = U(0, 0, 1, -19), Size = U(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Muted, Text = slot:upper(), ZIndex = 3, Parent = plate })
		e.slots[slot] = { plate = plate, name = name }
	end

	e.speedBox = make("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(1, 1), Position = U(1, -20, 1, -14), Size = UDim2.fromOffset(190, 96), Parent = root })
	e.speed = label({ Font = UI.Big, TextSize = 84, Size = U(1, -46, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.5, Text = "0", Parent = e.speedBox })
	label({ TextSize = 15, Position = U(1, -40, 1, -36), Size = UDim2.fromOffset(40, 18), TextColor3 = UI.Muted, Text = "MPH", Parent = e.speedBox })

	-- drift charge
	e.charge = UI.plate({ Name = "Charge", AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromOffset(150, 14), Visible = false, Parent = root })
	e.chargeFill = make("Frame", { BackgroundColor3 = UI.Gold, Position = U(0, 3, 0, 3), Size = U(0, 0, 1, -6), Parent = e.charge }, { UI.corner(4) })

	e.shout = label({
		Font = UI.Big, TextSize = 120, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(900, 130),
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3, TextTransparency = 1, Text = "", Parent = root,
	})
	e.news = label({
		Font = UI.Big, TextSize = 40, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(800, 46),
		TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4, TextTransparency = 1, Text = "", Parent = root,
	})
	e.keys = UI.plate({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromOffset(780, 40), Parent = root })
	e.keysText = label({ TextSize = 16, TextWrapped = true, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = e.keys })
	-- one lesson of the tutorial, in the same place as the key hints
	e.lesson = UI.plate({ Name = "Lesson", AnchorPoint = V2(0.5, 0.5), Visible = false, Parent = root })
	e.lessonText = label({ TextSize = 16, TextWrapped = true, Position = U(0, 14, 0, 0), Size = U(1, -112, 1, 0), Parent = e.lesson })
	e.skip = UI.button({ Name = "Skip", Text = "SKIP", TextSize = 14, AnchorPoint = V2(1, 0.5), Position = U(1, -8, 0.5, 0), Size = UDim2.fromOffset(80, 36), Selectable = true, Parent = e.lesson }, function()
		actions.skip()
	end)
	-- spectators
	e.watch = UI.plate({ AnchorPoint = V2(0.5, 1), Visible = false, Size = UDim2.fromOffset(520, 52), Parent = root })
	e.watchText = label({ TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Position = U(0, 62, 0, 0), Size = U(1, -254, 1, 0), Parent = e.watch })
	local function button(name, text, x, w, fn)
		return UI.button({ Name = name, Text = text, Font = UI.Big, TextSize = 22, Position = U(0, x, 0, 6), Size = UDim2.fromOffset(w, 40), Parent = e.watch }, fn)
	end
	button("PreviousCar", "<", 8, 48, function()
		actions.watch(-1)
	end)
	button("NextCar", ">", 334, 48, function()
		actions.watch(1)
	end)
	e.back = button("BackToGarage", "GARAGE", 390, 122, function()
		actions.leave()
	end)
	gui.Parent = parent
	return root, scale
end

-- text: the lesson, or nil when there is none
function Hud.lesson(text)
	e.lesson.Visible = text ~= nil
	e.lessonText.Text = text or ""
end

-- name: whose car a spectator is looking at, or nil for drivers
function Hud.watching(name)
	watched = name
	e.watch.Visible = name ~= nil
	e.watchText.Text = name and "WATCHING " .. name or ""
end
function Hud.isWatching()
	return watched ~= nil
end

local function placeBars(compact)
	e.lesson.AnchorPoint = compact and V2(0.5, 1) or V2(0.5, 0.5)
	e.lesson.Size = compact and UDim2.fromOffset(300, 60) or UDim2.fromOffset(780, 52)
	e.lesson.Position = compact and U(0.5, 8, 1, -12) or UDim2.fromScale(0.5, 0.74)
	e.lessonText.TextSize = compact and 14 or 16
	e.lessonText.Position = U(0, compact and 10 or 14, 0, 0)
	e.lessonText.Size = U(1, compact and -86 or -112, 1, 0)
	e.skip.Size = UDim2.fromOffset(compact and 62 or 80, compact and 44 or 36)
	e.watch.Position = compact and U(0.5, 0, 1, -12) or UDim2.new(0.5, 0, 1, -136)
end

-- compact: phones. The dock moves to the top, out of the way of thumbs.
function Hud.layout(compact)
	e.mapFit.Scale = compact and 0.72 or 1
	e.dock.AnchorPoint = compact and V2(0.5, 0) or V2(0.5, 1)
	e.dock.Position = compact and U(0.5, 24, 0, 14) or U(0.5, 0, 1, -14)
	e.feed.AnchorPoint = compact and V2(0, 0) or V2(1, 0)
	e.feed.Position = compact and U(0, 14, 0, 134) or U(1, -14, 0, 172)
	e.feed.Size = UDim2.fromOffset(300, compact and 76 or 128)
	feedLines = compact and 3 or 5
	e.shout.TextSize = compact and 84 or 120
	e.shout.Position = UDim2.fromScale(0.5, compact and 0.6 or 0.34)
	e.news.TextSize = compact and 30 or 40
	e.news.Position = UDim2.fromScale(0.5, compact and 0.42 or 0.2)
	-- on phones the hint sits between the two groups of buttons
	e.keys.AnchorPoint = compact and V2(0.5, 1) or V2(0.5, 0.5)
	e.keys.Size = compact and UDim2.fromOffset(300, 52) or UDim2.fromOffset(780, 40)
	e.keys.Position = compact and U(0.5, 8, 1, -12) or UDim2.fromScale(0.5, 0.74)
	placeBars(compact)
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
		LayoutOrder = order, TextSize = 14, Size = U(1, 0, 0, 22), Text = "  " .. text, TextColor3 = color or UI.Text,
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
	if #lines > feedLines then
		table.sort(lines, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
end

local HINTS = {
	keyboard = "WASD drive    SPACE drift    SHIFT nitro    R reset    Ram rivals to steal parts!",
	gamepad = "RT drive    LT brake    RB drift    A nitro    Y reset    Ram rivals to steal parts!",
	touch = "Hold DRIFT in bends.\nRam rivals to steal parts!",
}
function Hud.device(device)
	e.back.Text = device == "gamepad" and "GARAGE (B)" or device == "keyboard" and "GARAGE (G)" or "GARAGE"
	e.skip.Text = device == "keyboard" and "SKIP (T)" or "SKIP"
	if device == "gamepad" then
		e.skip.Text = "SKIP (up)"
	end
	e.speedBox.Visible = device ~= "touch"
	e.keysText.Text = HINTS[device]
end

function Hud.show(on, roster, myId)
	e.gui.Enabled = on
	if not on then
		return
	end
	e.loadout = nil
	Hud.lesson(nil)
	Hud.watching(nil)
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
		Hud.mark(car, car.id == myId)
	end
	Hud.race({ place = #roster, lap = 1, time = 0, steals = 0 })
end

-- the dot of one car on the map
function Hud.mark(car, me)
	local size = me and 12 or 8
	if e.dots[car.id] then
		e.dots[car.id]:Destroy()
	end
	e.dots[car.id] = make("Frame", {
		AnchorPoint = V2(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = me and 6 or 5,
		BackgroundColor3 = me and UI.Accent or car.human and UI.Good or UI.Bad, Parent = e.map,
	}, { UI.make("UICorner", { CornerRadius = UDim.new(1, 0) }), UI.stroke(UI.Plate, 1) })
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
