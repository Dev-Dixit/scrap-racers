-- Plays a whole visit with the real server and the real client joined by a fake Roblox:
-- join, buy, race three laps, results, back to the garage, leave. Time is simulated.
local roblox = require("@lune/roblox")
local fs, luau = require("@lune/fs"), require("@lune/luau")
local H = require("./harness")
local env = require("./robloxEnv")
local Instance = roblox.Instance

---------------------------------------------------------------- simulated time, signals, remotes
local now, sleepers = 0, {}
local function resume(co, ...)
	local good, err = coroutine.resume(co, ...)
	if not good then
		error(debug.traceback(co, tostring(err)), 0)
	end
end
local task = {}
function task.wait(t)
	local co = coroutine.running()
	table.insert(sleepers, { at = now + (t or 1 / 60), co = co })
	return coroutine.yield()
end
function task.spawn(fn, ...)
	local co = type(fn) == "thread" and fn or coroutine.create(fn)
	resume(co, ...)
	return co
end
function task.delay(t, fn, ...)
	local args = table.pack(...)
	table.insert(sleepers, { at = now + t, co = coroutine.create(function() fn(table.unpack(args)) end) })
end
local function runSleepers()
	for i = #sleepers, 1, -1 do
		local s = sleepers[i]
		if s and s.at <= now then
			table.remove(sleepers, i)
			resume(s.co)
		end
	end
end
local function signal()
	local s = { fns = {} }
	function s:Connect(fn) table.insert(self.fns, fn) return { Disconnect = function() end } end
	function s:Wait()
		table.insert(self.fns, coroutine.running())
		return coroutine.yield()
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			if type(fn) == "thread" then
				table.remove(self.fns, table.find(self.fns, fn))
			end
			task.spawn(fn, ...)
		end
	end
	return s
end
-- what the network does to arguments: copies, and refuses what Roblox cannot send
local function wire(v)
	if type(v) ~= "table" then
		assert(type(v) ~= "function", "functions cannot be sent")
		if type(v) == "buffer" then
			local b = buffer.create(buffer.len(v))
			buffer.copy(b, 0, v)
			return b
		end
		return v
	end
	local out, array, named = {}, #v > 0, false
	for k, x in v do
		assert(type(k) == "string" or type(k) == "number", "bad key")
		named = named or type(k) == "string"
		out[k] = wire(x)
	end
	assert(not (array and named), "mixed tables lose data on the way")
	return out
end
local LATENCY, LOSS, dice = 0.05, 0.03, env.Random.new(8)
local traffic = { biggest = 0, bytes = 0 }
local function remote(unreliable)
	local r = { OnServerEvent = signal(), OnClientEvent = signal() }
	local function send(target, ...)
		local args = table.pack(...)
		for i = 1, args.n do
			args[i] = wire(args[i])
			if type(args[i]) == "buffer" then
				traffic.biggest = math.max(traffic.biggest, buffer.len(args[i]))
			end
		end
		if unreliable and dice:NextNumber() < LOSS then
			return
		end
		task.delay(LATENCY, function() target:Fire(table.unpack(args, 1, args.n)) end)
	end
	function r:FireServer(...) send(self.OnServerEvent, r.player, ...) end
	function r:FireClient(_, ...) send(self.OnClientEvent, ...) end
	return r
end
local realWire = wire
wire = function(v)
	return typeof(v) == "Instance" and v or realWire(v)
end

---------------------------------------------------------------- the parts of Roblox that lune lacks
local quiet = { Connect = function() end }
local function property(class, name, value)
	local store = setmetatable({}, { __mode = "k" })
	roblox.implementProperty(class, name, function(i)
		local v = store[i]
		return v == nil and value or v
	end, function(i, v) store[i] = v end)
end
-- lune runs implementMethod callbacks on its own scheduler, which breaks simulated time;
-- a property that returns a plain function does not
local function method(class, name, fn)
	roblox.implementProperty(class, name, function() return fn end, function() end)
end
property("GuiObject", "InputBegan", quiet)
property("GuiObject", "InputEnded", quiet)
local pressed = {}
roblox.implementProperty("GuiButton", "Activated", function(b)
	return { Connect = function(_, fn) pressed[b] = fn end }
end)
property("BasePart", "LocalTransparencyModifier", 0)
property("Camera", "ViewportSize", roblox.Vector2.new(1280, 720))
property("Sound", "IsPlaying", false)
property("Sound", "TimePosition", 0)
property("Configuration", "UserId", 4242)
property("Configuration", "DisplayName", "Tester")
property("Configuration", "ReplicationFocus", nil)
for class, names in { ParticleEmitter = { "Emit" }, Sound = { "Play", "Stop" }, Terrain = { "WriteVoxels", "FillBall", "SetMaterialColor" } } do
	for _, name in names do
		method(class, name, function() end)
	end
end
local pivots = 0
method("PVInstance", "PivotTo", function(model, frame)
	pivots += 1
	assert(frame.X == frame.X, "pivot is not a number")
	if model:IsA("Model") and model.PrimaryPart then
		model.PrimaryPart.CFrame = frame
	end
end)
method("Instance", "GetPropertyChangedSignal", function() return quiet end)
local attributeSignal = signal()
method("Instance", "GetAttributeChangedSignal", function() return attributeSignal end)
method("Instance", "WaitForChild", function(i, name) return i:FindFirstChild(name) end)

local Workspace = Instance.new("DataModel"):GetService("Workspace")
for _, class in { "Terrain", "Camera" } do
	Instance.new(class).Parent = Workspace
end
pcall(function()
	Workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 720)
end)
local playersFolder = Instance.new("Folder")
local player = Instance.new("Configuration") -- lune does not open up real Player objects
player.Parent = playersFolder
player.Name = "Tester"
local playerGui = Instance.new("Folder")
playerGui.Name = "PlayerGui"
playerGui.Parent = player

local heartbeat, joining, leaving, frameStep = signal(), signal(), signal(), nil
local saved, writes = {}, 0
local keys = {}
local closing
local Net = { Action = remote(), Event = remote(), Input = remote(true), Snapshot = remote(true) }
for _, r in Net do
	r.player = player
end
property("Folder", "LocalPlayer", player)
property("Folder", "PlayerAdded", joining)
property("Folder", "PlayerRemoving", leaving)
method("Folder", "GetPlayers", function() return { player } end)
method("Folder", "GetPlayerByUserId", function(_, id)
	return id == 4242 and player.Parent and player or nil
end)
local g
local services = {
	Players = playersFolder,
	RunService = {
		Heartbeat = heartbeat, IsStudio = function() return false end,
		BindToRenderStep = function(_, _, _, fn) frameStep = fn end,
	},
	DataStoreService = { GetDataStore = function()
		return { UpdateAsync = function(_, key, fn)
			local new = fn(saved[key] and wire(saved[key]))
			if new then
				saved[key] = wire(new)
				writes += 1
			end
			return new
		end }
	end },
	Workspace = Workspace, SoundService = Instance.new("Folder"),
	StarterGui = { SetCoreGuiEnabled = function() end },
	TweenService = { Create = function() return { Play = function() end } end },
	CollectionService = {
		GetTagged = function() return {} end,
		GetInstanceAddedSignal = function() return quiet end, GetInstanceRemovedSignal = function() return quiet end,
	},
	UserInputService = {
		InputBegan = quiet, InputEnded = quiet, TouchEnabled = false, KeyboardEnabled = true, GamepadEnabled = false,
		IsKeyDown = function(_, k) return keys[k.Name] == true end, IsGamepadButtonDown = function() return false end,
		GetGamepadState = function() return {} end, GetFocusedTextBox = function() return nil end,
	},
}
local SourceRandom = env.Random
function SourceRandom:Shuffle(list)
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end
env.TweenInfo = { new = function() end }
env.task, env.warn = task, function(...) print("WARN", ...) end
env.os = setmetatable({ clock = function() return now end }, { __index = os })
env.game = {
	JobId = "test-server",
	BindToClose = function(_, fn) closing = fn end,
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return { Shared = g.shared, Net = Net, WaitForChild = function(self, n) return self[n] end }
		end
		return services[name] or error("service " .. name)
	end,
}
g = H.fresh(env)

---------------------------------------------------------------- the visit
-- lune reads files asynchronously, so every script is read before simulated time starts
local sources, modules = {}, {}
local function readAll(node)
	if node.ClassName == "ModuleScript" then
		sources[node] = fs.readFile(node._path)
	end
	for _, kid in node._kids do
		readAll(kid)
	end
end
for _, tree in { g.shared, g.server, g.client } do
	readAll(tree)
end
env.typeof, env.Vector3, env.CFrame, env.Color3, env.Enum =
	typeof, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
local function req(node)
	if not modules[node] then
		local scope = table.clone(env)
		scope.script, scope.require = node, req
		modules[node] = table.pack(luau.load(sources[node], { debugName = node._path, environment = scope, codegenEnabled = true })())
	end
	return modules[node][1]
end
g.require = req
modules[g.client.Audio] = { { play = function() end, loop = function() end, stopLoops = function() end } } -- lune has no sound
local function load(node)
	task.spawn(req, node)
end
local seen, seat = {}, { log = {} }
local realFire = Net.Event.FireClient
function Net.Event:FireClient(p, name, ...)
	seen[name] = (seen[name] or 0) + 1
	seat.log[name] = table.pack(...)
	if name == "Match" then
		local kind = (...).type
		seen["Match:" .. kind] = (seen["Match:" .. kind] or 0) + 1
	end
	realFire(self, p, name, ...)
end
load(g.server.Main)
load(g.client.Main)
attributeSignal:Fire()

local Track = g.require(g.shared.Track)
local camera = Workspace.CurrentCamera
local slowest = 0
local function run(seconds, each)
	local stop = now + seconds
	while now < stop do
		now += 1 / 60
		runSleepers()
		heartbeat:Fire(1 / 60)
		local t = os.clock()
		frameStep(1 / 60)
		slowest = math.max(slowest, os.clock() - t)
		if each and each() then
			return true
		end
	end
	return false
end
local function press(text)
	for button, fn in pressed do
		if button.Text == text and button.Parent then
			fn()
			return true
		end
	end
	return false
end
-- drives from the picture on screen: follow the road under the camera
local function drive()
	local at, look = camera.CFrame.Position, camera.CFrame.LookVector
	local s = Track.projectMain(at.X, at.Z)
	local x, _, z = Track.point(s + 75, 0)
	local dx, dz = x - at.X, z - at.Z
	local side = (look.X * dz - look.Z * dx) / math.sqrt(dx * dx + dz * dz)
	keys.W, keys.A, keys.D = true, side < -0.05, side > 0.05
	keys.LeftShift = math.abs(side) < 0.05
	return false
end

H.test("the garage opens and the profile arrives", function()
	run(6)
	H.ok(seen.Profile and seen.Lobby, "profile and lobby messages")
	H.eq(seat.log.Lobby[1].loading, false)
end)
H.test("buying: refused when poor", function()
	Net.Action:FireServer("Buy", "Paint", "Teal")
	Net.Action:FireServer("Buy", "Paint", 5)
	Net.Action:FireServer("Nonsense")
	run(1)
	H.eq(seat.log.Shop[1], false)
	H.eq(seat.log.Shop[2], "Not enough scrap")
end)
H.test("the race button starts a race and the car drives to the flag", function()
	H.ok(press("RACE!"), "the button is there")
	H.ok(run(4, function() return seen.Race end), "race starts for a lone player")
	run(2)
	H.eq(camera.CFrame.X == camera.CFrame.X, true)
	H.ok(run(330, function() drive() return seen.Results end), "results arrive")
	local rows = seat.log.Results[1]
	local mine
	for i, r in rows do
		if r.key == 4242 then
			mine = r
			print(string.format("        finished %s in place %d, time %s, best lap %s, %d stolen", tostring(r.finished), i, tostring(r.time), tostring(r.bestLap), r.steals))
		end
	end
	H.eq(#rows, 8)
	H.ok(mine and mine.finished, "the player finished")
	H.ok(seen["Match:Pickup"] and seen["Match:Lap"] >= 2 and seen["Match:Go"] == 1, "race events")
	print(`        packets up to {traffic.biggest} bytes; slowest client frame {math.floor(slowest * 1e4) / 10} ms`)
	H.ok(traffic.biggest < 900, "fits unreliable packets")
end)
H.test("the reward is paid once and saved", function()
	local reward, profile = seat.log.Reward[1], seat.log.Profile[1]
	H.eq(profile.scrap, 50 + reward.total)
	H.eq(profile.races, 1)
	run(1)
	H.eq(saved.u4242.scrap, profile.scrap)
end)
H.test("back to the garage, shopping works, a second race starts", function()
	H.ok(run(16, function() return seen.Garage end), "garage reopens")
	Net.Action:FireServer("Buy", "Paint", "Teal")
	run(1)
	H.eq(seat.log.Shop[1], true)
	H.eq(seat.log.Profile[1].paint, "Teal")
	seen.Race = nil
	H.ok(press("RACE!"))
	H.ok(run(4, function() return seen.Race end), "second race")
	run(20, drive)
end)
H.test("leaving in the middle of a race saves and releases the lock", function()
	player.Parent = nil
	leaving:Fire(player)
	run(3)
	H.eq(saved.u4242.paint, "Teal")
	H.eq(saved.u4242.lock, nil)
	closing()
end)
if H.finish() > 0 then
	error("tests failed", 0)
end
