-- Builds the cars and every screen without Roblox and saves them for preview.
-- Usage: lune run tests/exportClient <folder>
local fs, process, serde = require("@lune/fs"), require("@lune/process"), require("@lune/serde")
local roblox = require("@lune/roblox")
local H = require("./harness")
local env = require("./robloxEnv")
local signal = { Connect = function() end, Once = function() end }
for class, names in {
	GuiButton = { "Activated" }, GuiObject = { "InputBegan", "InputEnded" },
} do
	for _, name in names do
		roblox.implementProperty(class, name, function()
			return signal
		end)
	end
end
local services = {
	Players = {}, MarketplaceService = { GetProductInfoAsync = function(_, id)
		return { IsForSale = true, PriceInRobux = id == 1 and 199 or 99 }
	end },
	TweenService = { Create = function() return { Play = function() end } end },
	UserInputService = { InputBegan = signal, InputEnded = signal, LastInputTypeChanged = signal, GetLastInputType = function() end, TouchEnabled = true, KeyboardEnabled = false, GamepadEnabled = false },
	GuiService = {},
	SoundService = env.Instance.new("Folder"),
}
env.TweenInfo = { new = function() end }
env.task = { delay = function() end, spawn = function(fn)
	fn()
end }
-- the same loader, with the client's services available
local g
env.Color3, env.Enum = roblox.Color3, roblox.Enum
env.game = { GetService = function(_, name)
	return services[name] or name == "ReplicatedStorage" and { Shared = g.shared } or error("service " .. name)
end }
g = H.fresh(env)
local out = process.args[1]
local function parts(root)
	local list = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			local c = item.Color
			table.insert(list, { item.ClassName == "WedgePart" and "Wedge" or item.Shape.Name, { item.CFrame:GetComponents() },
				{ item.Size.X, item.Size.Y, item.Size.Z }, { c.R, c.G, c.B }, item.Material.Name, false, nil, item.Transparency })
		end
	end
	return list
end

local CarModel, Catalog, Config = g.require(g.client.CarModel), g.require(g.shared.PartCatalog), g.require(g.shared.Config)
local yard = env.Instance.new("Folder")
local loads = { {}, { Engine = "V8", Wheels = "OffRoad", Front = "RamPlate", Back = "Armour" },
	{ Engine = "Turbine", Wheels = "Slick", Front = "Plough", Back = "NitroTank" }, { Engine = "Rocket", Wheels = "Spiked", Front = "Saw", Back = "Magnet" } }
for i, l in loads do
	local car = CarModel.new(yard, { paint = Config.Shop.Paint[({ 1, 2, 3, 5 })[i]].Id, trail = "None" })
	car.root.CFrame = roblox.CFrame.new((i - 2.5) * 15, 0, 0) * roblox.CFrame.Angles(0, 0.55, 0)
	local first = car.root.CFrame
	for _, p in car.model:GetDescendants() do
		if p:IsA("BasePart") and p ~= car.root then
			p.CFrame = first * p.CFrame
		end
	end
	car:addEffects({ trail = "Ember" })
	car:setLoadout(Catalog.pack(l))
	for _, other in { 0, 255, Catalog.pack(l) } do -- swapping must leave no orphans
		car:setLoadout(other)
	end
	car:pose(first, 0, 0, 1 / 60)
	print("car", i, "parts", #parts(car.model))
end
fs.writeFile(out .. "/cars.json", serde.encode("json", { parts = parts(yard) }))
-- the shop's paints and roof ornaments
yard = env.Instance.new("Folder")
local paints = Config.Shop.Paint
for i = 1, 7 do
	local topper = ({ "Trophy", "Vulture", "Scorpion" })[(i - 1) % 3 + 1]
	local car = CarModel.new(yard, { paint = paints[#paints - 7 + i].Id, trail = "None", topper = topper })
	local at = roblox.CFrame.new(((i - 1) % 4 - 1.5) * 13, 0, ((i - 1) // 4 - 1) * 19) * roblox.CFrame.Angles(0, 0.55, 0)
	for _, p in car.model:GetDescendants() do
		if p:IsA("BasePart") and p ~= car.root then
			p.CFrame = at * p.CFrame
		end
	end
	car.root.CFrame = at
	car:setLoadout(0)
end
fs.writeFile(out .. "/looks.json", serde.encode("json", { parts = parts(yard) }))

local function gui(item)
	local node = { class = item.ClassName, name = item.Name, kids = {} }
	local function u2(v)
		return { v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset }
	end
	local function col(c)
		return string.format("rgb(%d,%d,%d)", c.R * 255, c.G * 255, c.B * 255)
	end
	if item:IsA("GuiObject") then
		node.pos, node.size, node.anchor = u2(item.Position), u2(item.Size), { item.AnchorPoint.X, item.AnchorPoint.Y }
		node.bg, node.bgt, node.visible, node.rot, node.z = col(item.BackgroundColor3), item.BackgroundTransparency, item.Visible, item.Rotation, item.ZIndex
		node.order = item.LayoutOrder
		node.auto = item.AutomaticSize.Name
	end
	if item:IsA("TextLabel") or item:IsA("TextButton") then
		node.text, node.color, node.ts, node.font, node.align, node.tt, node.wrap =
			item.Text, col(item.TextColor3), item.TextSize, item.Font.Name, item.TextXAlignment.Name, item.TextTransparency, item.TextWrapped
	end
	if item:IsA("UICorner") then
		node.r = { item.CornerRadius.Scale, item.CornerRadius.Offset }
	elseif item:IsA("UIStroke") then
		node.color, node.w = col(item.Color), item.Thickness
	elseif item:IsA("UIGridLayout") then
		node.cell, node.gap = u2(item.CellSize), u2(item.CellPadding)
	elseif item:IsA("UIListLayout") then
		node.gap = item.Padding.Offset
	elseif item:IsA("UIPadding") then
		node.pad = { item.PaddingTop.Offset, item.PaddingRight.Offset, item.PaddingBottom.Offset, item.PaddingLeft.Offset }
	elseif item:IsA("ViewportFrame") then
		local cam = item:FindFirstChildWhichIsA("Camera")
		node.parts, node.cam = parts(item), { cam.CFrame:GetComponents() }
		return node
	end
	for _, child in item:GetChildren() do
		table.insert(node.kids, gui(child))
	end
	return node
end
local UI, Hud, Garage, Controls = g.require(g.client.Widgets), g.require(g.client.Hud), g.require(g.client.Garage), g.require(g.client.Controls)
local function shoot(name, roots, w, h)
	local list = {}
	h -= 58 -- Roblox's top bar
	for _, r in roots do
		r[3].layout(UI.fit(r[1], r[2], roblox.Vector2.new(w, h)))
		table.insert(list, gui(r[1]))
	end
	fs.writeFile(out .. "/ui_" .. name .. ".json", serde.encode("json", { w = w, h = h, scale = roots[1][2].Scale, roots = list }))
end
local screen = env.Instance.new("Folder")
local hr, hs = Hud.mount(screen, {})
local cr, cs = Controls.mount(screen)
for id, pass in Config.Passes do
	pass.Id = id
end
local gr, gs = Garage.mount(screen, function() end)
local Profile = g.require(g.server.Rules.Profile)
local p = Profile.new()
p.scrap, p.paints.Teal, p.paint, p.races, p.wins, p.steals, p.bestLap, p.parts.V8, p.part = 164, true, "Teal", 7, 2, 23, 51.37, true, "V8"
Garage.setProfile(p)
Garage.lobby({ phase = "Lobby", time = 18, players = { { id = 9, name = "You", ready = true }, { id = 8, name = "RivalKid", ready = false } } }, 9)
shoot("garage", { { gr, gs, Garage } }, 1280, 720)
shoot("garage_phone", { { gr, gs, Garage } }, 844, 390)
p.xp, p.toppers.Duck, p.topper = 2300, true, "Duck"
Garage.setProfile(p)
Garage.goals(Profile.goalsFor(p, 0, 1))
for _, page in { "Extra", "Goals", "Paint", "Robux" } do
	Garage.open(page)
	shoot("page_" .. page, { { gr, gs, Garage } }, page == "Goals" and 844 or 1280, page == "Goals" and 390 or 720)
end
local roster = {}
for i = 1, 8 do
	roster[i] = { id = i, name = Config.BotNames[i], human = i == 1 }
end
Hud.show(true, roster, 1)
Hud.device("keyboard")
for i = 1, 8 do
	local x, _, z = g.require(g.shared.Track).point(i * 300, 0)
	Hud.dot(i, x, z)
end
Hud.race({ place = 2, lap = 2, time = 74.31, best = 52.08, steals = 3 })
Hud.loadout(Catalog.pack(loads[4]))
Hud.car({ nitro = 70, burning = false, drift = 1, mode = 0, charge = 0.6 }, Catalog.stats(0), 88)
Hud.feed("Clank knocked off Grit's Turbine", UI.Muted)
Hud.feed("You sawed off Boltz's Magnet", UI.Good)
Hud.news("KNOCKED OFF A MAGNET!", UI.Good)
shoot("hud", { { hr, hs, Hud } }, 1280, 720)
Hud.show(true, roster, 1)
Hud.device("touch")
Hud.hint(false)
Hud.lesson("2 OF 3   Hold NITRO on a straight. Drifting fills the tank.")
shoot("phone", { { hr, hs, Hud }, { cr, cs, Controls } }, 844, 390)
Garage.device("gamepad")
local wins, laps = {}, {}
for i = 1, 10 do
	wins[i], laps[i] = { name = Config.BotNames[i], value = 80 - i * 7 }, { name = Config.BotNames[i + 3], value = 47 + i * 0.63 }
end
Garage.boards({ wins = wins, laps = laps })
Garage.daily({ ready = true, amount = 35, streak = 4 })
Garage.lobby({ phase = "Race", join = true, watch = true, players = { { id = 9, name = "You" }, { id = 8, name = "RivalKid", racing = true } } }, 9)
Garage.open("Top")
shoot("late", { { gr, gs, Garage } }, 1280, 720)
shoot("late_phone", { { gr, gs, Garage } }, 844, 390)
Hud.lesson(nil)
Hud.watching("Rusty Nell")
shoot("watching", { { hr, hs, Hud } }, 1280, 720)
local rows = {}
for i = 1, 8 do
	rows[i] = { name = Config.BotNames[i], human = i == 2, key = i == 2 and 9 or nil, finished = i < 8, time = 160 + i * 2.3, bestLap = 50 + i * 0.7, steals = i % 4, fastest = i == 1 }
end
Garage.showResults(rows, { total = 113, lines = { { label = "Finish", amount = 95 }, { label = "Parts knocked off", amount = 18 } } }, 9)
shoot("results", { { gr, gs, Garage } }, 1280, 720)
Garage.layout(true)
Garage.showResults(rows, { total = 113, lines = { { label = "Finish", amount = 95 } } }, 9)
shoot("results_phone", { { gr, gs, Garage } }, 844, 390)
print("screens done")
