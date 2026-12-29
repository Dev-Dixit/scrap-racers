-- A small stand-in for Roblox: simulated time, remotes with lag and loss, saves, players.
-- It runs the real server and client scripts, several servers at once if needed.
local roblox = require("@lune/roblox")
local fs, luau = require("@lune/fs"), require("@lune/luau")
local H = require("./harness")
local baseEnv = require("./robloxEnv")
local Instance = roblox.Instance

local Fake = { now = 0, latency = 0.05, loss = 0.03, warnings = {}, biggest = 0, names = {} }
local EPOCH = 1700000000

---------------------------------------------------------------- simulated time and signals
local sleepers = {}
local function resume(co, ...)
	local good, err = coroutine.resume(co, ...)
	if not good then
		error(debug.traceback(co, tostring(err)), 0)
	end
end
local task = {}
Fake.task = task
function task.wait(t)
	table.insert(sleepers, { at = Fake.now + math.max(t or 0, 1 / 60), co = coroutine.running() })
	return coroutine.yield()
end
function task.spawn(fn, ...)
	local co = type(fn) == "thread" and fn or coroutine.create(fn)
	resume(co, ...)
	return co
end
task.defer = task.spawn
function task.delay(t, fn, ...)
	local args = table.pack(...)
	local co = coroutine.create(function()
		fn(table.unpack(args, 1, args.n))
	end)
	table.insert(sleepers, { at = Fake.now + t, co = co })
	return co
end
function task.cancel(co)
	for i, s in sleepers do
		if s.co == co then
			table.remove(sleepers, i)
			return
		end
	end
end
local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function()
			local i = table.find(self.fns, fn)
			if i then
				table.remove(self.fns, i)
			end
		end }
	end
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
Fake.signal = signal
local quiet = { Connect = function() return { Disconnect = function() end } end }

-- what the network does to arguments: copies, and refuses what Roblox cannot send
local function wire(v)
	if type(v) == "buffer" then
		local b = buffer.create(buffer.len(v))
		buffer.copy(b, 0, v)
		return b
	elseif type(v) ~= "table" then
		assert(type(v) ~= "function", "functions cannot be sent")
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

---------------------------------------------------------------- what lune's Instances lack
local function property(class, name, value)
	local store = setmetatable({}, { __mode = "k" })
	roblox.implementProperty(class, name, function(i)
		local v = store[i]
		if v == nil then
			return value
		end
		return v
	end, function(i, v)
		store[i] = v
	end)
end
-- lune runs implementMethod callbacks on its own scheduler, which breaks simulated time;
-- a property that returns a plain function does not
local function method(class, name, fn)
	roblox.implementProperty(class, name, function()
		return fn
	end, function() end)
end
property("GuiObject", "InputBegan", quiet)
property("GuiObject", "InputEnded", quiet)
local pressed = {}
roblox.implementProperty("GuiButton", "Activated", function(b)
	return { Connect = function(_, fn)
		pressed[b] = fn
	end }
end)
property("BasePart", "LocalTransparencyModifier", 0)
for _, name in { "UserId", "DisplayName", "ReplicationFocus", "Kicked" } do
	property("Configuration", name, nil)
end
method("Configuration", "Kick", function(p, message)
	p.Kicked = message
	task.delay(0, function()
		Fake.leave(p)
	end)
end)
for class, names in { ParticleEmitter = { "Emit" }, Terrain = { "WriteVoxels", "FillBall", "SetMaterialColor" } } do
	for _, name in names do
		method(class, name, function() end)
	end
end
method("PVInstance", "PivotTo", function(model, frame)
	assert(frame.X == frame.X, "pivot is not a number")
	if model:IsA("Model") and model.PrimaryPart then
		model.PrimaryPart.CFrame = frame
	end
end)
method("Instance", "GetPropertyChangedSignal", function()
	return quiet
end)
local attributeSignal = signal()
method("Instance", "GetAttributeChangedSignal", function()
	return attributeSignal
end)
method("Instance", "WaitForChild", function(i, name)
	return i:FindFirstChild(name)
end)
for _, name in { "LocalPlayer", "PlayerAdded", "PlayerRemoving", "GetPlayers", "GetPlayerByUserId", "GetNameFromUserIdAsync" } do
	property("Folder", name, nil)
end
baseEnv.Random.Shuffle = function(self, list)
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

---------------------------------------------------------------- saves, shared by every server
-- cloud.fail(key): return a message to make a request throw; cloud.delay: seconds per request
function Fake.cloud()
	local cloud = { data = {}, delay = 0, writes = 0, ordered = {} }
	local function request(key)
		if cloud.delay > 0 then
			task.wait(cloud.delay)
		end
		local problem = cloud.fail and cloud.fail(key)
		if problem then
			error(problem, 0)
		end
	end
	cloud.service = {
		GetDataStore = function()
			return {
				UpdateAsync = function(_, key, fn)
					request(key)
					local new = fn(cloud.data[key] and wire(cloud.data[key]))
					if new ~= nil then
						cloud.data[key] = wire(new)
						cloud.writes += 1
						return wire(new)
					end
					return nil
				end,
			}
		end,
		GetOrderedDataStore = function(_, name)
			local list = cloud.ordered[name] or {}
			cloud.ordered[name] = list
			return {
				SetAsync = function(_, key, value)
					request(key)
					assert(type(value) == "number" and value % 1 == 0, "ordered stores hold whole numbers")
					list[key] = value
				end,
				GetSortedAsync = function(_, ascending, size)
					request(name)
					local page = {}
					for key, value in list do
						table.insert(page, { key = key, value = value })
					end
					table.sort(page, function(a, b)
						if ascending then
							return a.value < b.value
						end
						return a.value > b.value
					end)
					while #page > size do
						table.remove(page)
					end
					return { GetCurrentPage = function()
						return page
					end }
				end,
			}
		end,
	}
	return cloud
end

---------------------------------------------------------------- loading scripts
-- lune reads files asynchronously, so every script is read before simulated time starts
local tree = H.fresh(baseEnv)
local sources = {}
local function readAll(node)
	if node.ClassName == "ModuleScript" then
		sources[node] = fs.readFile(node._path)
	end
	for _, kid in node._kids do
		readAll(kid)
	end
end
for _, part in { tree.shared, tree.server, tree.client } do
	readAll(part)
end
Fake.tree = tree

local function machine(services, extra, sounds)
	local env, modules = table.clone(baseEnv), {}
	if sounds then -- lune's Sound cannot play; this one remembers what it was told
		env.Instance = { new = function(class)
			if class ~= "Sound" then
				return Instance.new(class)
			end
			local sound = { IsPlaying = false, plays = 0 }
			function sound:Play()
				self.IsPlaying = true
				self.plays += 1
				sounds[self.Name] = self
			end
			function sound:Stop()
				self.IsPlaying = false
			end
			return sound
		end }
	end
	env.typeof, env.Vector3, env.CFrame, env.Color3, env.Enum =
		typeof, roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum
	env.NumberRange = roblox.NumberRange
	env.TweenInfo = { new = function() end }
	env.task = task
	env.warn = function(...)
		table.insert(Fake.warnings, table.concat({ ... }, " "))
	end
	env.os = setmetatable({
		clock = function()
			return Fake.now
		end,
		time = function()
			return EPOCH + math.floor(Fake.now)
		end,
	}, { __index = os })
	env.game = {
		JobId = "",
		GetService = function(_, name)
			return services[name] or error("service " .. name)
		end,
	}
	for k, v in extra or {} do
		env.game[k] = v
	end
	local function req(node)
		if not modules[node] then
			local scope = table.clone(env)
			scope.script, scope.require = node, req
			local fn = luau.load(sources[node], { debugName = node._path, environment = scope, codegenEnabled = true })
			modules[node] = table.pack(fn())
		end
		return modules[node][1]
	end
	return req, modules
end

---------------------------------------------------------------- servers and players
local dice = baseEnv.Random.new(8)
local servers, homes, clients = {}, {}, {}

local function newWorkspace()
	local place = Instance.new("DataModel"):GetService("Workspace")
	for _, class in { "Terrain", "Camera" } do
		Instance.new(class).Parent = place
	end
	pcall(function()
		place.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 720)
	end)
	return place
end

-- options: { cloud, jobId, world = build the real canyon, setup = fn(server) before Main runs }
function Fake.server(options)
	local server = { players = {}, joining = signal(), leaving = signal(), heartbeat = signal(), closers = {}, events = {} }
	server.cloud = options.cloud or Fake.cloud()
	local folder = Instance.new("Folder")
	folder.PlayerAdded, folder.PlayerRemoving = server.joining, server.leaving
	folder.GetPlayers = function()
		return table.clone(server.players)
	end
	folder.GetPlayerByUserId = function(_, id)
		for _, p in server.players do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	folder.GetNameFromUserIdAsync = function(_, id)
		return Fake.names[id] or error("no such user")
	end
	server.folder = folder
	local function remote(name, unreliable)
		local r = { OnServerEvent = signal() }
		function r:FireClient(p, ...)
			local args = table.pack(...)
			for i = 1, args.n do
				args[i] = wire(args[i])
				if type(args[i]) == "buffer" then
					Fake.biggest = math.max(Fake.biggest, buffer.len(args[i]))
				end
			end
			if name == "Event" then
				local log = server.events[p]
				log[args[1]] = table.pack(table.unpack(args, 2, args.n))
				log.count[args[1]] = (log.count[args[1]] or 0) + 1
				table.insert(log.all, args)
				if args[1] == "Match" then
					local kind = "Match:" .. args[2].type
					log.count[kind] = (log.count[kind] or 0) + 1
				end
			end
			if unreliable and dice:NextNumber() < Fake.loss then
				return
			end
			task.delay(Fake.latency, function()
				if clients[p] then
					clients[p].remotes[name].OnClientEvent:Fire(table.unpack(args, 1, args.n))
				end
			end)
		end
		server.remotes[name] = r
	end
	server.remotes = {}
	remote("Action")
	remote("Event")
	remote("Input", true)
	remote("Snapshot", true)
	server.analytics, server.badges = {}, {}
	-- game passes: market.owned["user:pass"], market.fail makes requests throw
	local market = { owned = {}, finished = signal() }
	server.market = market
	local function note(kind)
		return function(_, player, ...)
			table.insert(server.analytics, { kind = kind, player = player, ... })
		end
	end
	local replicated = { Shared = tree.shared, Net = server.remotes }
	local services = {
		Players = folder, ReplicatedStorage = replicated, Workspace = newWorkspace(),
		RunService = { Heartbeat = server.heartbeat, IsStudio = function()
			return options.studio == true
		end },
		DataStoreService = server.cloud.service,
		AnalyticsService = {
			LogCustomEvent = note("custom"), LogEconomyEvent = note("economy"),
			LogOnboardingFunnelStepEvent = note("onboarding"), LogFunnelStepEvent = note("funnel"),
		},
		MarketplaceService = { PromptGamePassPurchaseFinished = market.finished, UserOwnsGamePassAsync = function(_, id, pass)
			assert(not market.fail, "no answer")
			local answer = market.owned[id .. ":" .. pass] == true
			if market.slow then
				task.wait(market.slow)
			end
			return answer
		end },
		BadgeService = { AwardBadgeAsync = function(_, id, badge)
			table.insert(server.badges, { id, badge })
			return true
		end, UserHasBadgeAsync = function()
			return false
		end },
		HttpService = { GenerateGUID = function()
			server.guid = (server.guid or 0) + 1
			return options.jobId .. "-guid-" .. server.guid
		end },
	}
	server.workspace = services.Workspace
	server.require, server.modules = machine(services, {
		JobId = options.jobId or "server",
		PrivateServerId = "",
		BindToClose = function(_, fn)
			table.insert(server.closers, fn)
		end,
	})
	if not options.world then
		server.modules[tree.server.World.Builder] = { { build = function() end } }
	end
	-- lets a test look inside the running race
	local Match = server.require(tree.server.Match)
	local new = Match.new
	Match.new = function(...)
		server.match = new(...)
		return server.match
	end
	if options.setup then
		options.setup(server)
	end
	table.insert(servers, server)
	task.spawn(server.require, tree.server.Main)
	return server
end

function Fake.join(server, id, name)
	local p = Instance.new("Configuration") -- lune does not open up real Player objects
	p.Name = name
	Fake.names[id] = name
	p.UserId, p.DisplayName = id, name
	p.Parent = server.folder
	server.events[p] = { count = {}, all = {} }
	homes[p] = server
	table.insert(server.players, p)
	server.joining:Fire(p)
	attributeSignal:Fire()
	return p, server.events[p]
end

function Fake.leave(p)
	local server = homes[p]
	local i = table.find(server.players, p)
	if not i then
		return
	end
	table.remove(server.players, i)
	p.Parent = nil
	clients[p] = nil
	server.leaving:Fire(p)
end

-- a message from the player's machine, without running a whole client
function Fake.act(p, ...)
	homes[p].remotes.Action.OnServerEvent:Fire(p, ...)
end

-- what Roblox does at shutdown: everybody leaves, then BindToClose gets 30 seconds
function Fake.shutdown(server)
	local open = 0
	for _, fn in server.closers do
		open += 1
		task.spawn(function()
			fn()
			open -= 1
		end)
	end
	for _, p in table.clone(server.players) do
		Fake.leave(p)
	end
	local start = Fake.now
	while open > 0 and Fake.now - start < 30 do
		Fake.run(1 / 60)
	end
	server.dead = true
	return Fake.now - start
end
-- a crash: nothing gets to run any more
function Fake.crash(server)
	server.dead = true
	server.cloud = nil
	for _, p in server.players do
		clients[p] = nil
	end
end

---------------------------------------------------------------- the player's machine
-- options: { touch, gamepad, audio = module stand-in }
function Fake.client(p, options)
	options = options or {}
	local server = homes[p]
	local client = { keys = {}, padButtons = {}, remotes = {}, sounds = {}, core = {}, player = p }
	clients[p] = client
	for name, r in server.remotes do
		client.remotes[name] = { OnClientEvent = signal(), FireServer = function(_, ...)
			local args = table.pack(...)
			for i = 1, args.n do
				args[i] = wire(args[i])
			end
			if name == "Input" and dice:NextNumber() < Fake.loss then
				return
			end
			task.delay(Fake.latency, function()
				if homes[p] == server and p.Parent then
					r.OnServerEvent:Fire(p, table.unpack(args, 1, args.n))
				end
			end)
		end }
	end
	local gui = Instance.new("Folder")
	gui.Name = "PlayerGui"
	gui.Parent = p
	client.gui = gui
	local folder = Instance.new("Folder")
	folder.LocalPlayer = p
	client.workspace = newWorkspace()
	client.lighting = {
		ExposureCompensation = 0.1, Brightness = 3, FindFirstChild = function(self, name)
			return self[name]
		end, Bloom = { Intensity = 0.55, Threshold = 1.5 },
	}
	client.input = {
		InputBegan = signal(), InputEnded = signal(), LastInputTypeChanged = signal(),
		TouchEnabled = options.touch == true, KeyboardEnabled = not options.touch, GamepadEnabled = options.gamepad == true,
		GetLastInputType = function()
			return client.lastInput or roblox.Enum.UserInputType.Keyboard
		end,
		IsKeyDown = function(_, k)
			return client.keys[k.Name] == true
		end,
		IsGamepadButtonDown = function(_, _, k)
			return client.padButtons[k.Name] == true
		end,
		GetGamepadState = function()
			return {}
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	}
	client.guiService = { SelectedObject = nil, IsTenFootInterface = function() return false end }
	local req, modules = machine({
		Players = folder, ReplicatedStorage = { Shared = tree.shared, Net = client.remotes, WaitForChild = function(self, n)
			return self[n]
		end },
		Workspace = client.workspace, SoundService = {}, Lighting = client.lighting,
		MarketplaceService = { PromptGamePassPurchase = function(_, who, pass)
			assert(who == p)
			client.prompted = pass
		end, GetProductInfoAsync = function(_, pass)
			assert(not server.market.fail, "no answer")
			return { IsForSale = true, PriceInRobux = pass + 100 }
		end },
		GuiService = client.guiService, UserInputService = client.input,
		TextChatService = { FindFirstChildOfClass = function() return client.chat end },
		RunService = { BindToRenderStep = function(_, _, _, fn)
			client.frame = fn
		end, IsStudio = function() return false end },
		StarterGui = { SetCoreGuiEnabled = function(_, kind, on)
			client.core[kind.Name] = on
		end },
		TweenService = { Create = function()
			return { Play = function() end, Cancel = function() end }
		end },
		CollectionService = { GetTagged = function()
			return {}
		end, GetInstanceAddedSignal = function()
			return quiet
		end, GetInstanceRemovedSignal = function()
			return quiet
		end },
	}, nil, client.sounds)
	client.require, client.modules = req, modules
	if options.setup then
		options.setup(client)
	end
	-- lune has no real screen; options.size is the usable area
	req(tree.client.Widgets).screenSize = function()
		return options.size or roblox.Vector2.new(1280, 662)
	end
	client.chat = {}
	-- every empty slot gets a sound, so that tests can hear whether the code uses it
	local Sounds = req(tree.shared.Sounds)
	for name, id in Sounds do
		Sounds[name] = id == "" and "rbxassetid://1" or id
	end
	function client.playing(name)
		return client.sounds[name] ~= nil and client.sounds[name].IsPlaying
	end
	function client.played(name)
		return client.sounds[name] and client.sounds[name].plays or 0
	end
	task.spawn(req, tree.client.Main)
	attributeSignal:Fire()
	return client
end

-- the player picks up a gamepad, touches the screen, ...
function Fake.uses(client, kind)
	client.lastInput = roblox.Enum.UserInputType[kind]
	client.input.LastInputTypeChanged:Fire(client.lastInput)
end
function Fake.padPress(client, key)
	client.input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode[key], UserInputType = roblox.Enum.UserInputType.Gamepad1 }, false)
end

-- presses a visible button on this client by its text or name
function Fake.finds(client, label)
	for button in pressed do
		local alive, here = pcall(function()
			return button:IsDescendantOf(client.gui) and button.Visible and button.Text == label
		end)
		if alive and here then
			return button
		end
	end
	return nil
end
function Fake.press(client, label)
	for button, fn in pressed do
		local alive, here = pcall(function() -- buttons of closed pages are destroyed
			return button.Parent ~= nil and button:IsDescendantOf(client.gui)
		end)
		if alive and here and (button.Text == label or button.Name == label) then
			fn()
			return true
		end
	end
	return false
end

-- the first visible button on this client that a gamepad cannot reach, or nil
function Fake.selectable(client)
	for button in pressed do
		local alive, bad = pcall(function()
			return button:IsDescendantOf(client.gui) and not button.Selectable and button:FindFirstAncestorOfClass("ScreenGui").Enabled
		end)
		if alive and bad then
			return button
		end
	end
	return nil
end

function Fake.run(seconds, each)
	local stop = Fake.now + seconds
	while Fake.now < stop - 1e-9 do
		Fake.now += 1 / 60
		for i = #sleepers, 1, -1 do
			local s = sleepers[i]
			if s and s.at <= Fake.now then
				table.remove(sleepers, i)
				resume(s.co)
			end
		end
		for _, server in servers do
			if not server.dead then
				server.heartbeat:Fire(1 / 60)
			end
		end
		for _, client in clients do
			if client.frame then
				client.frame(1 / 60)
			end
		end
		if each and each() then
			return true
		end
	end
	return false
end

Fake.wire = wire
return Fake
