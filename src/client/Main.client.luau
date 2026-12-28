-- Starts the player's side: garage first, then races as the server calls them.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = ReplicatedStorage:WaitForChild("Net")
local Config = require(Shared.Config)
local Shop = require(Shared.Shop)
local PartCatalog = require(Shared.PartCatalog)
local Layout = require(Shared.Layout)
local Audio = require(script.Parent.Audio)
local CarModel = require(script.Parent.CarModel)
local Controls = require(script.Parent.Controls)
local Garage = require(script.Parent.Garage)
local Hud = require(script.Parent.Hud)
local Race = require(script.Parent.Race)
local Scenery = require(script.Parent.Scenery)
local UI = require(script.Parent.Widgets)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = Workspace.CurrentCamera

local race: any = nil
local held = false -- the race is over but its last picture stays behind the results
local profile: any = nil
local passes = {} -- which game passes the player has
local reward: any = nil
local taught = false -- the tutorial was shown or skipped in this visit
local display: any = nil
local displayKey = ""
local clock = 0

-- the garage and the race screen list the players themselves, so Roblox's own list only covers them up
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	StarterGui:SetCoreGuiEnabled(kind, false)
end

local screens = {}
local setChat: () -> () = function() end
local function mount(module, ...)
	local root, scale = module.mount(playerGui, ...)
	table.insert(screens, { root, scale, module.layout })
end
local function watchNext(by)
	local id = race and race:nextCar(by)
	if id then
		Net.Action:FireServer("Watch", id)
	end
end
local function stopWatching()
	Net.Action:FireServer("Leave")
end
local function skipLessons()
	if race and race.tutorial then
		race.tutorial:stop()
	end
end
mount(Hud, { watch = watchNext, leave = stopWatching, skip = skipLessons })
local function honk()
	if race and race.me and not held and profile and profile.horn ~= "None" then
		Net.Action:FireServer("Horn")
	end
end
mount(Controls, honk)
mount(Garage, function(...)
	Net.Action:FireServer(...)
end)
local function fit()
	for _, screen in screens do
		local compact = UI.fit(screen[1], screen[2], UI.screenSize(screen[1].Parent))
		screen[3](compact)
	end
	setChat()
end
fit()
screens[1][1].Parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
Scenery.build(Workspace)
-- keys for the buttons in the race; the rest of the driving keys are in Controls
UserInputService.InputBegan:Connect(function(item, handled)
	if handled or not race or held then
		return
	end
	local key, K = item.KeyCode, Enum.KeyCode
	if Hud.isWatching() then
		if key == K.Left or key == K.A or key == K.ButtonL1 then
			watchNext(-1)
		elseif key == K.Right or key == K.D or key == K.ButtonR1 then
			watchNext(1)
		elseif key == K.G or key == K.ButtonB then
			stopWatching()
		end
	elseif key == K.T or key == K.DPadUp then
		skipLessons()
	elseif key == K.H or key == K.ButtonL3 then
		honk()
	end
end)
Controls.onDevice(function(device)
	Hud.device(device)
	Garage.device(device)
end)

-- the player's own buggy on the turntable
local function refreshDisplay()
	if not profile or race then
		return
	end
	local look = Shop.look(profile, passes)
	local key = look.paint .. look.trail .. profile.part .. look.topper
	if display and displayKey == key then
		return
	end
	if display then
		display:destroy()
	end
	displayKey = key
	display = CarModel.new(Workspace, look)
	display:addEffects(look)
	local loadout = {}
	if profile.part ~= "" then
		loadout[PartCatalog.Parts[profile.part].Slot] = profile.part
	end
	display:setLoadout(PartCatalog.pack(loadout))
end

local function endRace()
	if race then
		race:destroy()
		race = nil
	end
	held = false
end

-- Chat stays usable: it moves to whichever side is free. Track light and garage light differ.
local trackLight = {
	ExposureCompensation = Lighting.ExposureCompensation,
	Brightness = Lighting.Brightness,
	Bloom = nil :: any,
}
do
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom then
		trackLight.Bloom = { Intensity = bloom.Intensity, Threshold = bloom.Threshold }
	end
end
local chatRight = true
setChat = function()
	local chat = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chat then
		-- never wider than the strip the results leave free
		local size = UI.screenSize(screens[1][1].Parent)
		local free = size.X - (Garage.ResultsWidth + 24) * screens[1][2].Scale - 16
		local scale = math.clamp(free / Config.Look.ChatWidth, 0.5, Config.Look.ChatScale)
		chat.HorizontalAlignment = chatRight and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left
		chat.VerticalAlignment = Enum.VerticalAlignment.Center
		chat.WidthScale, chat.HeightScale = scale, Config.Look.ChatScale
	end
end
local function scene(inGarage)
	local garage = Config.Look.Garage
	Lighting.ExposureCompensation = inGarage and garage.ExposureCompensation or trackLight.ExposureCompensation
	Lighting.Brightness = inGarage and garage.Brightness or trackLight.Brightness
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom and trackLight.Bloom then
		bloom.Intensity = inGarage and garage.BloomIntensity or trackLight.Bloom.Intensity
		bloom.Threshold = inGarage and garage.BloomThreshold or trackLight.Bloom.Threshold
	end
	chatRight = inGarage
	setChat()
end
scene(true)

local on = {}
function on.Lobby(info)
	Garage.lobby(info, player.UserId)
end
function on.Profile(new)
	profile = new
	Garage.setProfile(new)
	Controls.hasHorn(new.horn ~= "None")
	refreshDisplay()
end
function on.Passes(new)
	passes = new
	Garage.passes(new)
	refreshDisplay()
end
function on.Saving(state)
	Garage.saving(state)
end
function on.Shop(good, text, bought)
	Garage.message(good, text)
	if bought then
		Audio.play("BuyItem")
	end
end
function on.Race(roster, picture)
	endRace()
	reward = nil
	if display then
		display:destroy()
		display = nil
	end
	Garage.show(false)
	Audio.music(nil)
	scene(false)
	race = Race.new(Workspace, roster, player.UserId, function(packet)
		Net.Input:FireServer(packet)
	end, picture, profile ~= nil and profile.races == 0 and not taught)
	taught = true
end
function on.Match(event)
	if race then
		race:event(event)
	end
end
function on.Reward(info)
	reward = info
	if race and not held then
		Hud.feed(`+{info.total} scrap`, UI.Gold)
		if info.levelUp then
			Hud.feed(`Driver level {info.levelUp}!`, UI.Good)
		end
	end
end
function on.Daily(offer)
	Garage.daily(offer)
end
function on.Goals(goals)
	Garage.goals(goals)
end
function on.Boards(boards)
	Garage.boards(boards)
end
function on.Results(rows)
	held = true
	Audio.stopLoops()
	Hud.show(false)
	Controls.show(false)
	Garage.showResults(rows, reward, player.UserId)
end
function on.Garage()
	endRace()
	scene(true)
	Garage.show(true)
	refreshDisplay()
end

Net.Event.OnClientEvent:Connect(function(name, ...)
	local handler = on[name]
	if handler then
		handler(...)
	end
end)
Net.Snapshot.OnClientEvent:Connect(function(packet)
	if race and not held then
		race:snapshot(packet)
	end
end)

local G = Layout.Garage
local floor = CFrame.new(G.x, G.y + 0.5, G.z) * CFrame.Angles(0, G.yaw, 0)

RunService:BindToRenderStep("ScrapRacers", Enum.RenderPriority.Camera.Value, function(dt)
	dt = math.min(dt, 0.1)
	clock += dt
	camera.CameraType = Enum.CameraType.Scriptable
	if race then
		if not held then
			race:update(dt, camera)
		end
		return
	end
	-- slow drift around the garage; the car sits right of the shop panel
	local sway = math.sin(clock * 0.18) * 3
	camera.FieldOfView = 58
	camera.CFrame = CFrame.lookAt(floor * Vector3.new(14 + sway, 9, -25), floor * Vector3.new(3.5, 4, 0))
	if display then
		display:pose(floor * CFrame.Angles(0, 0.6 + clock * 0.35, 0), 0, 0, dt)
		display:setEffect("flame", profile ~= nil and profile.part == "Rocket" and clock % 4 < 0.5)
	end
	Scenery.update(clock, dt, camera, 0)
	Audio.music("LobbyMusic")
	Audio.loop("CanyonAmbience", 0.5)
end)

if not player:GetAttribute("Loaded") then
	player:GetAttributeChangedSignal("Loaded"):Wait()
end
Net.Action:FireServer("Hello")
