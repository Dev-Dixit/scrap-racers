-- Runs the server: builds the canyon, keeps the garage open, runs races, pays and saves players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = ReplicatedStorage.Net
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Protocol = require(Shared.Protocol)
local Builder = require(script.Parent.World.Builder)
local Match = require(script.Parent.Match)
local InputQueue = require(script.Parent.Rules.InputQueue)
local Profile = require(script.Parent.Rules.Profile)
local Rewards = require(script.Parent.Rules.Rewards)
local Validate = require(script.Parent.Rules.Validate)
local Store = require(script.Parent.Store)

local STEP = 1 / Config.Net.StepsPerSecond
local GARAGE = Vector3.new(Layout.Garage.x, Layout.Garage.y + 6, Layout.Garage.z)

type Seat = {
	player: Player,
	session: any, -- the visit's hold on the save, see Store
	profile: any, -- nil while the save is loading
	pending: { (any) -> () }, -- changes to make once the profile is here
	unsaved: boolean, -- Studio without access to saves
	gone: boolean,
	giveUp: number,
	hello: boolean,
	ready: boolean,
	racing: boolean,
	queue: any,
	allowAction: (number) -> boolean,
	allowInput: (number) -> boolean,
	focus: Part,
}
local seats: { [Player]: Seat } = {}
local worldReady = false
local phase = "Lobby" -- Lobby, Race, Results
local timer = Config.Match.LobbyTime
local match: any = nil
local winStreak = 0
local closing = false
local paid: { [number]: boolean } = {} -- who has been paid for this race, by user id
local random = Random.new()

local function send(player: Player, ...)
	Net.Event:FireClient(player, ...)
end

local function each(filter: (Seat) -> boolean): { Seat }
	local list = {}
	for _, seat in seats do
		if seat.hello and filter(seat) then
			table.insert(list, seat)
		end
	end
	table.sort(list, function(a, b)
		return a.player.UserId < b.player.UserId
	end)
	return list
end

local function everyone(_seat)
	return true
end
local function isRacing(seat)
	return seat.racing
end

local function sendLobby()
	local list = {}
	local seated = each(everyone)
	for _, seat in seated do
		table.insert(list, { id = seat.player.UserId, name = seat.player.DisplayName, ready = seat.ready, racing = seat.racing })
	end
	local message = {
		phase = phase,
		players = list,
		time = phase == "Lobby" and #seated > 1 and math.ceil(timer) or nil,
		loading = not worldReady,
	}
	for _, seat in seated do
		send(seat.player, "Lobby", message)
	end
end

local function updateStats(seat: Seat)
	if not seat.profile then
		return
	end
	local stats = seat.player:FindFirstChild("leaderstats")
	if not stats then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		for _, name in { "Wins", "Scrap" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = folder
		end
		folder.Parent = seat.player
		stats = folder
	end
	local folder = stats :: any
	folder.Wins.Value = seat.profile.wins
	folder.Scrap.Value = seat.profile.scrap
end

local function sendProfile(seat: Seat)
	if not seat.profile then
		send(seat.player, "Saving", "loading")
		return
	end
	updateStats(seat)
	send(seat.player, "Profile", seat.profile)
	send(seat.player, "Saving", seat.unsaved and "off" or "ready")
end

-- Changes the profile now, or as soon as it has loaded.
local function change(seat: Seat, fn: (any) -> ())
	if seat.profile then
		fn(seat.profile)
	else
		table.insert(seat.pending, fn)
	end
end

local function save(seat: Seat, release: boolean)
	if not seat.profile or seat.unsaved then
		return
	end
	if seat.session:save(release) == "lost" and not seat.gone then
		-- another server owns this save: playing on here would be for nothing
		seat.player:Kick("Your save was opened on another server. Please rejoin.")
	end
end

-- Pays a racer. The first call per race counts, all others do nothing.
local function pay(car: any, position: number, finished: boolean)
	local player = car.human and Players:GetPlayerByUserId(car.key)
	local seat = player and seats[player]
	if not seat or paid[car.key] then
		return
	end
	paid[car.key] = true
	local bestLap, steals = car.racer.bestLap, car.steals
	local result = {
		position = position,
		finished = finished,
		steals = steals,
		bestLapOfRace = bestLap ~= nil and bestLap == match:fastestLap(), -- as things stand at the flag
		firstRace = seat.profile ~= nil and seat.profile.races == 0,
	}
	local reward, lines = Rewards.forRace(result)
	change(seat, function(profile)
		if not result.firstRace and profile.races == 0 then -- only known now that the save is here
			result.firstRace = true
			reward = Rewards.forRace(result)
		end
		Profile.addRace(profile, reward, finished and position or 0, steals, bestLap)
	end)
	send(seat.player, "Reward", { total = reward, lines = lines, position = position })
	if seat.profile then
		sendProfile(seat)
		task.spawn(save, seat, false)
	end
end

---------------------------------------------------------------- races

local function startRace(starters: { Seat })
	local entrants = {}
	for i = 1, math.min(#starters, Config.Match.MaxCars) do
		local seat = starters[i]
		seat.racing, seat.ready = true, false
		seat.queue = InputQueue.new()
		local look = seat.profile or Profile.new()
		table.insert(entrants, {
			name = seat.player.DisplayName,
			human = true,
			key = seat.player.UserId,
			startPart = look.part ~= "" and look.part or nil,
			paint = look.paint,
			trail = look.trail,
			getInput = function()
				return seat.queue:pop()
			end,
		})
	end
	local names = table.clone(Config.BotNames)
	random:Shuffle(names)
	local styles = table.clone(Config.BotStyles)
	random:Shuffle(styles)
	local paints = Config.Shop.Paint
	for i = #entrants + 1, Config.Match.MaxCars do
		table.insert(entrants, {
			name = names[i],
			style = styles[(i - 1) % #styles + 1],
			paint = paints[random:NextInteger(1, #paints)].Id,
			trail = "None",
			startPart = nil,
		})
	end
	random:Shuffle(entrants) -- the grid is a lottery
	local B = Config.Bots
	match = Match.new(entrants, {
		random = function()
			return random:NextNumber()
		end,
		botSkill = B.BaseSkill + math.clamp(winStreak * B.WinStreakStep, -B.WinStreakMax, B.WinStreakMax),
		emit = function(event)
			if event.type == "Bump" and event.force < 8 then
				return -- light rubbing is not news
			end
			for _, seat in each(isRacing) do
				send(seat.player, "Match", event)
			end
			if event.type == "Finish" then
				pay(match.cars[event.car], event.position, true)
			end
		end,
	})
	local roster = {}
	for i, entrant in entrants do
		roster[i] = {
			id = i, name = entrant.name, human = entrant.human == true, key = entrant.key,
			paint = entrant.paint, trail = entrant.trail,
		}
	end
	table.clear(paid)
	phase = "Race"
	for _, seat in each(isRacing) do
		send(seat.player, "Race", roster)
	end
	sendLobby()
end

local function finishRace()
	local results = match:results()
	local table_ = {}
	local humanWon, humans = false, false
	for i, r in results do
		table_[i] = {
			name = r.name, human = r.human, key = r.key, finished = r.finished, time = r.time,
			bestLap = r.bestLap, steals = r.steals, fastest = r.bestLapOfRace,
		}
		if r.human then
			humans = true
			humanWon = humanWon or r.position == 1
			pay(match.cars[r.id], r.position, r.finished) -- those who ran out of time
		end
	end
	if humans then
		winStreak = humanWon and math.max(winStreak, 0) + 1 or math.min(winStreak, 0) - 1
	end
	for _, seat in each(isRacing) do
		send(seat.player, "Results", table_, Config.Match.ResultsTime)
	end
	match = nil
	phase = "Results"
	timer = Config.Match.ResultsTime
end

local function openLobby()
	phase = "Lobby"
	timer = Config.Match.LobbyTime
	for _, seat in seats do
		if seat.racing then
			seat.racing, seat.ready = false, false
			seat.focus.Position = GARAGE
			send(seat.player, "Garage")
		end
	end
	sendLobby()
end

local sinceSnapshot = 0
local function sendSnapshot()
	local base
	for _, seat in each(isRacing) do
		if not base then
			base = Protocol.encodeSnapshot(match.tick, 0, match.cars)
		end
		local packet = buffer.create(buffer.len(base))
		buffer.copy(packet, 0, base)
		Protocol.setAck(packet, seat.queue.ack)
		Net.Snapshot:FireClient(seat.player, packet)
	end
end

local behind = 0
RunService.Heartbeat:Connect(function(dt)
	if not match then
		return
	end
	behind = math.min(behind + dt, STEP * 6) -- after a hiccup, slow down rather than leap
	while behind >= STEP and match do
		behind -= STEP
		match:step()
		sinceSnapshot += 1
		if sinceSnapshot >= Config.Net.SnapshotEvery then
			sinceSnapshot = 0
			sendSnapshot()
		end
		if match.tick % 15 == 0 then -- stream the canyon in around each car
			for _, car in match.cars do
				local player = car.human and Players:GetPlayerByUserId(car.key)
				local seat = player and seats[player]
				if seat then
					seat.focus.Position = Vector3.new(car.state.x + car.state.vx, car.state.y, car.state.z + car.state.vz)
				end
			end
		end
		if match.phase == "Done" then
			finishRace()
		end
	end
end)

task.spawn(function() -- garage clock, once a second
	while true do
		task.wait(1)
		if phase == "Results" then
			timer -= 1
			if timer <= 0 then
				openLobby()
			end
		elseif phase == "Lobby" and worldReady then
			local seated = each(everyone)
			local ready = each(function(seat)
				return seat.ready
			end)
			if #seated > 1 then
				timer -= 1
			else
				timer = Config.Match.LobbyTime
			end
			if #ready > 0 and (#ready == #seated or timer <= 0) then
				startRace(ready)
			else
				if timer <= 0 then
					timer = Config.Match.LobbyTime
				end
				sendLobby()
			end
		end
	end
end)

---------------------------------------------------------------- messages from players

local actions = {}

function actions.Hello(seat: Seat)
	if seat.hello then
		return
	end
	seat.hello = true
	sendProfile(seat)
	sendLobby()
end

function actions.Ready(seat: Seat, ready: boolean)
	if seat.hello and phase == "Lobby" then
		seat.ready = ready
		sendLobby()
	end
end

local function stillLoading(seat: Seat)
	if not seat.profile then
		send(seat.player, "Shop", false, "Your save is still loading")
		return true
	end
	return false
end

function actions.Buy(seat: Seat, kind: string, id: string)
	if stillLoading(seat) then
		return
	end
	local bought, message = Profile.buy(seat.profile, kind, id)
	send(seat.player, "Shop", bought, message, bought)
	if bought then
		sendProfile(seat)
	end
end

function actions.Equip(seat: Seat, kind: string, id: string)
	if stillLoading(seat) then
		return
	end
	local fitted, message = Profile.equip(seat.profile, kind, id)
	send(seat.player, "Shop", fitted, message)
	if fitted then
		sendProfile(seat)
	end
end

Net.Action.OnServerEvent:Connect(function(player, ...)
	local seat = seats[player]
	if not seat or not seat.allowAction(os.clock()) then
		return
	end
	local name, args = Validate.action(...)
	if name then
		actions[name](seat, table.unpack(args))
	end
end)

Net.Input.OnServerEvent:Connect(function(player, packet)
	local seat = seats[player]
	if not seat or not seat.racing or not match or not seat.allowInput(os.clock()) then
		return
	end
	local seq, inputs = Protocol.decodeInputs(packet, Config.Net.InputRedundancy)
	if seq then
		seat.queue:push(seq, inputs)
	end
end)

---------------------------------------------------------------- joining and leaving

local function join(player: Player)
	if seats[player] then
		return
	end
	local focus = Instance.new("Part")
	focus.Name = "Focus"
	focus.Anchored, focus.CanCollide, focus.CanQuery, focus.CanTouch = true, false, false, false
	focus.Transparency = 1
	focus.Size = Vector3.one
	focus.Position = GARAGE
	focus.Parent = Workspace
	player.ReplicationFocus = focus
	local N = Config.Net
	local seat: Seat = {
		player = player,
		session = Store.session(player.UserId),
		profile = nil,
		pending = {},
		unsaved = false,
		gone = false,
		giveUp = math.huge,
		hello = false,
		ready = false,
		racing = false,
		queue = InputQueue.new(),
		allowAction = Validate.limiter(N.ActionsPerSecond, N.ActionBurst),
		allowInput = Validate.limiter(N.InputPacketsPerSecond, N.InputPacketBurst),
		focus = focus,
	}
	seats[player] = seat
	player:SetAttribute("Loaded", true) -- the player's machine says Hello once it sees this

	local result = seat.session:load(function()
		-- after leaving, keep trying only while there is pay to hand over
		return closing or seat.gone and (#seat.pending == 0 or os.clock() > seat.giveUp)
	end)
	if result == "cancelled" then
		return
	end
	seat.unsaved = result == "unsaved"
	seat.profile = seat.session.profile
	for _, fn in seat.pending do
		fn(seat.profile)
	end
	table.clear(seat.pending)
	if seat.gone then
		save(seat, true)
	elseif seat.hello then
		sendProfile(seat)
	else
		updateStats(seat)
	end
end

local function leave(player: Player)
	local seat = seats[player]
	if not seat then
		return
	end
	seats[player] = nil
	seat.gone = true
	seat.giveUp = os.clock() + Config.Saving.LockTime * 2
	seat.focus:Destroy()
	if match and seat.racing then
		match:toBot(player.UserId)
	end
	sendLobby()
	save(seat, true)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, player in Players:GetPlayers() do
	task.spawn(join, player)
end

game:BindToClose(function()
	closing = true
	for player in table.clone(seats) do
		task.spawn(leave, player)
	end
	-- includes saves that PlayerRemoving started before this ran
	local start = os.clock()
	while Store.busy() > 0 and os.clock() - start < Config.Saving.CloseWait do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.Saving.AutosaveEvery)
		for player, seat in table.clone(seats) do
			if seats[player] then
				task.spawn(save, seat, false)
			end
		end
	end
end)

---------------------------------------------------------------- the canyon

local last = os.clock()
Builder.build(Workspace, Workspace.Terrain, function()
	if os.clock() - last > 0.02 then
		task.wait()
		last = os.clock()
	end
end)
worldReady = true
sendLobby()
