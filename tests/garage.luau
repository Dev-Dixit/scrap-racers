-- The garage and its sounds: namesakes, music, gamepad.
local roblox = require("@lune/roblox")
local H = require("./harness")
local Fake = require("./fakeRoblox")
local run = Fake.run

local function button(client, label)
	for _, item in client.gui:GetDescendants() do
		if item:IsA("TextButton") and (item.Text == label or item.Name == label) then
			return item
		end
	end
	return nil
end
local function hasText(client, text)
	for _, item in client.gui:GetDescendants() do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item.Text:find(text, 1, true) then
			local at = item
			while at:IsA("GuiObject") and at.Visible do
				at = at.Parent
			end
			if at:IsA("ScreenGui") and at.Enabled then
				return true
			end
		end
	end
	return false
end

H.test("namesakes do not see each other's READY", function()
	local server = Fake.server({ jobId = "names" })
	local a = Fake.join(server, 11, "Sam")
	local b, logb = Fake.join(server, 22, "Sam")
	local ca, cb = Fake.client(a), Fake.client(b)
	run(2)
	H.ok(Fake.press(ca, "RACE!"))
	run(0.5)
	H.eq(#logb.Lobby[1].players, 2)
	H.ok(button(ca, "READY!"), "the one who pressed is ready")
	H.ok(button(cb, "RACE!"), "the namesake is not")
	Fake.leave(a)
	Fake.leave(b)
	server.dead = true
end)

local cloud = Fake.cloud()
cloud.data.u5 = { version = 1, scrap = 900, parts = { Saw = true }, part = "Saw", races = 3 }
local server = Fake.server({ cloud = cloud, jobId = "sounds" })
local p, log = Fake.join(server, 5, "Ann")
local client = Fake.client(p)
H.test("garage: lobby music and ambience, and a sound for buying", function()
	run(2)
	H.ok(client.playing("LobbyMusic"), "lobby music")
	H.ok(client.playing("CanyonAmbience"), "ambience")
	H.eq(client.played("BuyItem"), 0)
	Fake.act(p, "Buy", "Paint", "Copper")
	run(0.5)
	H.eq(client.played("BuyItem"), 1)
	Fake.act(p, "Buy", "Paint", "Copper")
	run(0.5)
	H.eq(client.played("BuyItem"), 1, "not for a refused sale")
	Fake.act(p, "Equip", "Paint", "Rust")
	run(0.5)
	H.eq(client.played("BuyItem"), 1, "not for fitting")
end)
H.test("race: lobby music stops, race music, ambience and the saw play", function()
	Fake.press(client, "RACE!")
	run(3)
	H.ok(log.Race, "racing")
	H.ok(not client.playing("LobbyMusic"), "lobby music has stopped")
	H.ok(client.playing("RaceMusic"), "race music")
	H.ok(client.playing("CanyonAmbience"), "ambience")
	H.ok(client.playing("EngineLoop"), "engine")
	H.ok(client.playing("SawLoop"), "a car with a saw is near")
	run(4)
	server.match.phase = "Done"
	run(1)
	H.ok(not client.playing("EngineLoop") and not client.playing("SawLoop"), "the engine is off for the results")
	run(15)
	H.ok(log.Garage, "back in the garage")
	H.ok(client.playing("LobbyMusic") and not client.playing("RaceMusic"), "music changes back")
end)

H.test("gamepad: selection, pages, buying and starting without a mouse", function()
	local gui = client.guiService
	H.eq(gui.SelectedObject, nil, "no selection box for keyboard players")
	Fake.uses(client, "Gamepad1")
	run(0.1)
	H.ok(gui.SelectedObject, "something is selected at once")
	H.ok(hasText(client, "LB / RB"), "hints for the gamepad")
	Fake.padPress(client, "ButtonR1")
	run(0.1)
	H.ok(gui.SelectedObject and gui.SelectedObject:IsDescendantOf(client.gui), "a tile of the new page is selected")
	Fake.padPress(client, "ButtonR1")
	run(0.1)
	H.ok(hasText(client, "Traffic Cone"), "extras page")
	Fake.padPress(client, "ButtonR1")
	run(0.1)
	H.ok(hasText(client, "Bare buggy"), "parts page")
	local go = button(client, "RACE!")
	H.eq(go.NextSelectionLeft ~= nil, true, "the race button leads back to the shop")
	-- every tile leads somewhere on the right in the end
	local at, steps = gui.SelectedObject, 0
	while at and at ~= go and steps < 9 do
		at, steps = at.NextSelectionRight, steps + 1
	end
	H.eq(at, go, "and the shop leads to the race button")
	H.ok(go.NextSelectionUp and go.NextSelectionUp.Name == "Daily", "up to the daily reward")
	H.ok(Fake.selectable(client, go) == nil, "every visible button can be selected")
	Fake.padPress(client, "ButtonX")
	run(0.3)
	H.ok(button(client, "READY!"), "X starts the race")
	run(3)
	H.eq(gui.SelectedObject, nil, "no selection while driving, or nitro would press buttons")
	H.ok(hasText(client, "RB drift"), "gamepad hints in the race")
	Fake.uses(client, "Keyboard")
	run(0.1)
	H.ok(hasText(client, "SPACE drift"), "keyboard hints come back")
	server.dead = true
	Fake.leave(p)
end)

H.test("touch buttons follow the device in use", function()
	local s = Fake.server({ jobId = "touch" })
	local q = Fake.join(s, 6, "Bo")
	local c = Fake.client(q, { touch = true, gamepad = true, size = roblox.Vector2.new(750, 311) })
	run(2)
	Fake.uses(c, "Touch")
	Fake.press(c, "RACE!")
	run(3)
	H.ok(c.gui.TouchControls.Enabled, "touch buttons although a gamepad is paired")
	Fake.uses(c, "Gamepad1")
	run(0.1)
	H.ok(not c.gui.TouchControls.Enabled, "they go away once the gamepad is used")
	s.dead = true
	Fake.leave(q)
end)

if H.finish() > 0 then
	error("tests failed", 0)
end
