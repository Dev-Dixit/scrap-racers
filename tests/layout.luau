-- Measures the real screens at several sizes: nothing may overlap, leave the screen or be too small.
local roblox = require("@lune/roblox")
local H = require("./harness")
local Fake = require("./fakeRoblox")

local TOPBAR = 58
-- usable size (without top bar and notch), touch
local SCREENS = {
	{ name = "1280x720", w = 1280, h = 662 },
	{ name = "1920x1080", w = 1920, h = 1022 },
	{ name = "1366x768", w = 1366, h = 710 },
	{ name = "1024x768 tablet", w = 1024, h = 710, touch = true },
	{ name = "844x390 phone with notch", w = 750, h = 311, touch = true, phone = true },
	{ name = "667x375 small phone", w = 667, h = 317, touch = true, phone = true },
	{ name = "932x430 large phone", w = 838, h = 351, touch = true, phone = true },
}

-- absolute rectangle of a GuiObject, following parents, UIScale included
local function rect(item, w, h)
	if item:IsA("ScreenGui") then
		return 0, 0, w, h, 1
	end
	local px, py, pw, ph, s = rect(item.Parent, w, h)
	local own = 1
	for _, child in item:GetChildren() do
		if child:IsA("UIScale") then
			own = child.Scale
		end
	end
	local S, P, A = item.Size, item.Position, item.AnchorPoint
	-- a UIScale multiplies the object's own size and the scale handed to its children
	local ww = (S.X.Scale * pw + S.X.Offset * s) * own
	local hh = (S.Y.Scale * ph + S.Y.Offset * s) * own
	return px + P.X.Scale * pw + P.X.Offset * s - A.X * ww, py + P.Y.Scale * ph + P.Y.Offset * s - A.Y * hh, ww, hh, s * own
end
local function overlap(a, b)
	return a[1] < b[1] + b[3] - 0.5 and b[1] < a[1] + a[3] - 0.5 and a[2] < b[2] + b[4] - 0.5 and b[2] < a[2] + a[4] - 0.5
end
local function shown(item)
	while item and not item:IsA("ScreenGui") do
		if item:IsA("GuiObject") and not item.Visible then
			return false
		end
		item = item.Parent
	end
	return item ~= nil and item.Enabled
end

local function check(screen, client, where, skip)
	local boxes = {}
	for _, gui in client.gui:GetChildren() do
		if gui.Enabled then
			for _, item in gui.Root:GetChildren() do
				if item:IsA("GuiObject") and item.Visible and not (skip and skip(item)) then
					local x, y, w, h = rect(item, screen.w, screen.h)
					local round = item:FindFirstChildOfClass("UICorner")
					table.insert(boxes, { x, y, w, h, name = item.Name ~= item.ClassName and item.Name or item:IsA("TextLabel") and item.Text or item.ClassName .. "@" .. math.floor(x) .. "," .. math.floor(y), round = round and round.CornerRadius.Scale > 0 })
				end
			end
		end
	end
	for i, a in boxes do
		H.ok(a[1] >= -0.5 and a[2] >= -0.5 and a[1] + a[3] <= screen.w + 0.5 and a[2] + a[4] <= screen.h + 0.5,
			`{screen.name} {where}: {a.name} leaves the screen ({math.floor(a[1])}, {math.floor(a[2])}, {math.floor(a[3])} x {math.floor(a[4])})`)
		for j = i + 1, #boxes do
			H.ok(not overlap(a, boxes[j]), `{screen.name} {where}: {a.name} overlaps {boxes[j].name}`)
		end
	end
	if not screen.phone then -- Roblox's chat, at its default size times our scale; phones keep it closed
		local w, h = 475 * client.chat.WidthScale, 275 * client.chat.HeightScale
		local middle = (screen.h + TOPBAR) / 2 - TOPBAR
		local left = client.chat.HorizontalAlignment == roblox.Enum.HorizontalAlignment.Left
		local chat = { left and 8 or screen.w - 8 - w, middle - h / 2, w, h }
		for _, a in boxes do
			H.ok(not overlap(a, chat), `{screen.name} {where}: chat covers {a.name}`)
		end
	end
end
local function readable(screen, client, where)
	for _, item in client.gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item.Text ~= "" and shown(item) then
			local _, _, w, h, s = rect(item, screen.w, screen.h)
			local size = item.TextSize * s
			H.ok(size >= 11, `{screen.name} {where}: "{item.Text}" is only {math.floor(size * 10) / 10} px`)
			local inGrid = item.Parent:FindFirstChildOfClass("UIGridLayout") or item.Parent.Parent:FindFirstChildOfClass("UIGridLayout")
			if inGrid then -- tiles get their size from the grid
				w = (inGrid.CellSize.X.Offset - 10) * s
			end
			local lines = item.TextWrapped and math.floor(h / size / 1.1 + 0.05) or 1
			if item.TextTruncate == roblox.Enum.TextTruncate.None and item.Font ~= roblox.Enum.Font.Bangers then
				local need = #item.Text * size * 0.56
				H.ok(need <= w * math.max(lines, 1) * 1.02, `{screen.name} {where}: "{item.Text}" does not fit`)
			end
		end
	end
end

for i, screen in SCREENS do
	local cloud = Fake.cloud()
	cloud.data.u1 = { version = 1, scrap = 99999, horns = { Beep = true }, horn = "Beep", xp = 9000 }
	local server = Fake.server({ cloud = cloud, jobId = "layout" .. i })
	local people = {}
	for id = 1, 8 do
		people[id] = Fake.join(server, id, "LongPlayerName" .. id)
	end
	local client = Fake.client(people[1], { touch = screen.touch, size = roblox.Vector2.new(screen.w, screen.h), setup = function(c)
		for id, pass in c.require(Fake.tree.shared.Config).Passes do
			pass.Id = id
		end
	end })
	Fake.run(1)
	for id = 2, 8 do
		Fake.act(people[id], "Hello")
	end
	Fake.run(1.5)
	H.test(screen.name .. ": garage", function()
		H.eq(client.core.PlayerList, false, "Roblox's player list is off")
		check(screen, client, "garage")
		readable(screen, client, "garage")
		Fake.press(client, "PARTS")
		readable(screen, client, "parts")
		for _, page in { "EXTRAS", "GOALS", "ROBUX" } do
			Fake.press(client, page)
			check(screen, client, page)
			readable(screen, client, page)
		end
		local longest = {}
		for place = 1, 10 do
			longest[place] = { name = "WWWWWWWWWWWWWWWWWWWW", value = 100000 }
		end
		local laps = {}
		for place = 1, 10 do
			laps[place] = { name = "WWWWWWWWWWWWWWWWWWWW", value = 419.99 }
		end
		client.remotes.Event.OnClientEvent:Fire("Boards", { wins = longest, laps = laps })
		Fake.press(client, "TOP")
		check(screen, client, "leaderboards")
		readable(screen, client, "leaderboards")
	end)
	for id = 1, 8 do
		Fake.act(people[id], "Ready", true)
	end
	Fake.run(2.5)
	H.test(screen.name .. ": race", function()
		H.ok(client.gui.TouchControls.Root.Horn.Visible, "a horn button for those who have a horn")
		local flying = function(item) -- big short-lived words may cross anything
			return item:IsA("TextLabel")
		end
		check(screen, client, "race", flying)
		readable(screen, client, "race")
	end)
	Fake.run(5)
	H.test(screen.name .. ": tutorial", function()
		H.ok(client.gui.Hud.Root:FindFirstChild("Lesson").Visible, "a lesson is on")
		local drifting = client.gui.Hud.Root:FindFirstChild("Charge")
		drifting.Visible = true
		check(screen, client, "tutorial", function(item)
			return item:IsA("TextLabel")
		end)
		readable(screen, client, "tutorial")
	end)
	local late = Fake.join(server, 9, "LateJoinerWithAName")
	local lateClient = Fake.client(late, { touch = screen.touch, size = roblox.Vector2.new(screen.w, screen.h) })
	server.match:toBot(8)
	for _, car in server.match.cars do
		car.was = nil
	end
	Fake.run(3)
	H.test(screen.name .. ": arriving during a race", function()
		H.ok(Fake.finds(lateClient, "JOIN IN"), "both buttons")
		check(screen, lateClient, "late")
		readable(screen, lateClient, "late")
		Fake.press(lateClient, "WATCH")
		Fake.run(1)
		check(screen, lateClient, "watching", function(item)
			return item:IsA("TextLabel")
		end)
		readable(screen, lateClient, "watching")
	end)
	server.match.phase = "Done"
	Fake.run(1)
	H.test(screen.name .. ": results", function()
		check(screen, client, "results")
		readable(screen, client, "results")
	end)
	server.dead = true
	Fake.leave(people[1])
	Fake.leave(late)
end

if H.finish() > 0 then
	error("tests failed", 0)
end
