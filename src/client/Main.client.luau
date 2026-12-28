-- Starts the player's side: garage first, then races as the server calls them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = ReplicatedStorage:WaitForChild("Net")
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
local reward: any = nil
local display: any = nil
local displayKey = ""
local clock = 0

for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	StarterGui:SetCoreGuiEnabled(kind, false)
end

local screens = {}
local function mount(root, scale)
	table.insert(screens, { root, scale })
end
mount(Hud.mount(playerGui))
mount(Controls.mount(playerGui))
mount(Garage.mount(playerGui, function(...)
	Net.Action:FireServer(...)
end))
local function fit()
	for _, screen in screens do
		UI.fit(screen[1], screen[2], camera.ViewportSize)
	end
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
Scenery.build(Workspace)

-- the player's own buggy on the turntable
local function refreshDisplay()
	if not profile or race then
		return
	end
	local key = profile.paint .. profile.trail .. profile.part
	if display and displayKey == key then
		return
	end
	if display then
		display:destroy()
	end
	displayKey = key
	display = CarModel.new(Workspace, profile)
	display:addEffects(profile)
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

local on = {}
function on.Lobby(info)
	Garage.lobby(info, player.DisplayName)
end
function on.Profile(new, canSave)
	profile = new
	Garage.setProfile(new, canSave)
	refreshDisplay()
end
function on.Shop(good, text)
	Garage.message(good, text)
end
function on.Race(roster)
	endRace()
	reward = nil
	if display then
		display:destroy()
		display = nil
	end
	Garage.show(false)
	race = Race.new(Workspace, roster, player.UserId, function(packet)
		Net.Input:FireServer(packet)
	end)
end
function on.Match(event)
	if race then
		race:event(event)
	end
end
function on.Reward(info)
	reward = info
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
	Audio.loop("LobbyMusic", 0.3)
end)

if not player:GetAttribute("Loaded") then
	player:GetAttributeChangedSignal("Loaded"):Wait()
end
Net.Action:FireServer("Hello")
