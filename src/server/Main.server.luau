-- Runs the server: builds the canyon, keeps the garage open, runs races, pays and saves players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Net = ReplicatedStorage.Net
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Levels = require(Shared.Levels)
local Shop = require(Shared.Shop)
local Protocol = require(Shared.Protocol)
local Builder = require(script.Parent.World.Builder)
local Match = require(script.Parent.Match)
local Analytics = require(script.Parent.Analytics)
local Badges = require(script.Parent.Badges)
local Boards = require(script.Parent.Boards)
local InputQueue = require(script.Parent.Rules.InputQueue)
local Passes = require(script.Parent.Passes)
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
	watching: number?, -- the car a spectator looks at
	since: number, -- when they joined the server
	queue: any,
	passes: any, -- { [pass name] = true }
	nextHorn: number,
	taking: boolean, -- about to take over a bot's car
	allowAction: (number) -> boolean,
	allowInput: (number) -> boolean,
	focus: Part,
}
local seats: { [Player]: Seat } = {}
local worldReady = false
local phase = "Lobby" -- Lobby, Race, Results
local timer = Config.Match.LobbyTime
local match: any = nil
local roster: { any } = {} -- the cars of this race as players see them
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
local function seesRace(seat)
	return seat.racing or seat.watching ~= nil
end
local function today()
	return os.time() // 86400
end

local function sendLobby(filter: ((Seat) -> boolean)?)
	local list = {}
	local seated = each(everyone)
	for _, seat in seated do
		table.insert(list, { id = seat.player.UserId, name = seat.player.DisplayName, ready = seat.ready, racing = seat.racing, level = seat.profile and (Levels.of(seat.profile.xp)) or nil })
	end
	local message = {
		phase = phase,
		players = list,
		time = phase == "Lobby" and #seated > 1 and math.ceil(timer) or nil,
		loading = not worldReady,
	}
	for _, seat in seated do
		-- can this player still get a car in the race that is running?
		local id = seat.player.UserId
		message.join = phase == "Race" and not seat.racing and not paid[id] and match:freeCar(id) ~= nil
		message.watch = phase == "Race" and not seat.racing
		if not filter or filter(seat) then
			send(seat.player, "Lobby", message)
		end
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
	send(seat.player, "Daily", Profile.daily(seat.profile, today()))
	send(seat.player, "Goals", Profile.goalsFor(seat.profile, today(), seat.player.UserId))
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

-- asks Roblox again which passes the player has
local function refreshPasses(seat: Seat)
	local before = seat.passes
	local passes, changed = Passes.check(seat.player, before)
	if seat.gone then
		return
	elseif seat.passes ~= before then -- a purchase came in while we waited: these answers are old
		refreshPasses(seat)
	elseif changed then
		seat.passes = passes
		if seat.hello then
			send(seat.player, "Passes", passes)
		end
	end
end
Passes.onBought(function(player, pass)
	local seat = seats[player]
	if seat then
		seat.passes = table.clone(seat.passes)
		seat.passes[pass.Key] = true
		send(player, "Passes", seat.passes)
		send(player, "Shop", true, "Thank you! Your new looks are on the shop pages.", true)
		Analytics.event(player, "PassBought:" .. pass.Key)
	end
end)

-- after anything that may have earned a badge or a place on a board
local function honour(seat: Seat)
	if not seat.unsaved then
		Badges.check(seat.player, seat.profile)
		task.spawn(Boards.post, seat.player.UserId, seat.profile)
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
		share = match:share(car),
	}
	local reward, lines = Rewards.forRace(result)
	local tally = match:tally(car, position, finished)
	local total, levelUp = reward, nil
	change(seat, function(profile)
		if not result.firstRace and profile.races == 0 then -- only known now that the save is here
			result.firstRace = true
			reward = Rewards.forRace(result)
		end
		if finished and profile.races == 0 then
			Analytics.firstVisit(seat.player, 3)
		end
		local before = Levels.of(profile.xp)
		-- only a race driven from start to flag can be a win
		Profile.addRace(profile, reward, finished and result.share == 1 and position or 0, steals, bestLap)
		Analytics.earned(seat.player, reward, profile.scrap, false, "Race")
		local after = Levels.of(profile.xp)
		if after > before then
			levelUp = after
			Analytics.event(seat.player, "LevelUp", after)
		end
		for _, amount in Profile.countGoals(profile, today(), seat.player.UserId, tally) do
			table.insert(lines, { label = "Daily goal", amount = amount })
			total += amount
			Analytics.earned(seat.player, amount, profile.scrap, true, "Goal")
		end
	end)
	Analytics.event(seat.player, finished and "RaceFinish" or "RaceTimeout", position)
	send(seat.player, "Reward", { total = total, lines = lines, position = position, levelUp = levelUp })
	if seat.profile then
		sendProfile(seat)
		task.spawn(save, seat, false)
		honour(seat)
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
		Analytics.event(seat.player, "RaceStart", #starters)
		if seat.profile and seat.profile.races == 0 then
			Analytics.firstVisit(seat.player, 2)
		end
		table.insert(entrants, {
			name = seat.player.DisplayName,
			human = true,
			key = seat.player.UserId,
			startPart = look.part ~= "" and look.part or nil,
			look = Shop.look(look, seat.passes),
			getInput = function()
				return seat.queue:pop()
			end,
		})
	end
	local names = table.clone(Config.BotNames)
	random:Shuffle(names)
	local styles = table.clone(Config.BotStyles)
	random:Shuffle(styles)
	local paints = {} -- bots leave the paints that need a level to those who earned them
	for _, item in Config.Shop.Paint do
		if not item.Level and not item.Pass then
			table.insert(paints, item)
		end
	end
	for i = #entrants + 1, Config.Match.MaxCars do
		table.insert(entrants, {
			name = names[i],
			style = styles[(i - 1) % #styles + 1],
			look = { paint = paints[random:NextInteger(1, #paints)].Id, trail = "None" },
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
			if event.type == "Roster" then
				local entry = roster[event.car]
				entry.name, entry.human, entry.key = event.name, event.human, event.key
				entry.level, entry.gold = nil, nil -- a bot has none
				for key, value in event.look or {} do
					entry[key] = value
				end
			end
			for _, seat in each(seesRace) do
				send(seat.player, "Match", event)
			end
			if event.type == "Finish" then
				pay(match.cars[event.car], event.position, true)
			end
		end,
	})
	roster = {}
	for i, entrant in entrants do
		roster[i] = {
			id = i, name = entrant.name, human = entrant.human == true, key = entrant.key,
		}
		for key, value in entrant.look do
			roster[i][key] = value
		end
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
	for _, seat in each(seesRace) do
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
		task.spawn(refreshPasses, seat) -- a trial may be over, or a pass bought on the website
		if seesRace(seat) then
			seat.racing, seat.ready, seat.watching = false, false, nil
			seat.focus.Position = GARAGE
			send(seat.player, "Garage")
		end
	end
	sendLobby()
end

local sinceSnapshot = 0
local function sendSnapshot()
	local base
	for _, seat in each(seesRace) do
		if not base then
			base = Protocol.encodeSnapshot(match.tick, 0, match.cars)
		end
		local packet = buffer.create(buffer.len(base))
		buffer.copy(packet, 0, base)
		Protocol.setAck(packet, seat.queue.ack)
		Net.Snapshot:FireClient(seat.player, packet)
	end
end

local function follow(seat: Seat, car: any)
	local s = car.state
	seat.focus.Position = Vector3.new(s.x + s.vx, s.y, s.z + s.vz)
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
					follow(seat, car)
				end
			end
			for _, seat in seats do
				if seat.watching and not seat.racing then
					follow(seat, match.cars[seat.watching])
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
		elseif phase == "Race" then
			sendLobby(function(seat) -- whether a car is free changes as the race goes on
				return not seat.racing
			end)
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
	send(seat.player, "Passes", seat.passes)
	sendProfile(seat)
	send(seat.player, "Boards", Boards.latest)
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
	local bought, message, price = Profile.buy(seat.profile, kind, id)
	send(seat.player, "Shop", bought, message, bought)
	if bought then
		Analytics.spent(seat.player, price, seat.profile.scrap, kind .. ":" .. id)
		Analytics.firstVisit(seat.player, 4)
		sendProfile(seat)
	end
end

function actions.Equip(seat: Seat, kind: string, id: string)
	if stillLoading(seat) then
		return
	end
	local fitted, message = Profile.equip(seat.profile, seat.passes, kind, id)
	send(seat.player, "Shop", fitted, message)
	if fitted then
		sendProfile(seat)
	end
end

function actions.Daily(seat: Seat)
	if stillLoading(seat) then
		return
	end
	local amount = Profile.claimDaily(seat.profile, today())
	if amount then
		send(seat.player, "Shop", true, `Daily reward: +{amount} scrap. Day {seat.profile.dailyStreak} in a row!`, true)
		Analytics.earned(seat.player, amount, seat.profile.scrap, true, "Daily")
		sendProfile(seat)
		task.spawn(save, seat, false)
		honour(seat)
	end
end

-- opens the running race for somebody who is not in it
local function watch(seat: Seat, id: number)
	local first = seat.watching == nil
	seat.watching = id
	follow(seat, match.cars[id])
	if first then
		seat.ready = false
		local picture = match:picture()
		picture.watch = id
		send(seat.player, "Race", roster, picture)
	end
end

function actions.Watch(seat: Seat, id: number)
	if seat.hello and match and not seat.racing and match.cars[id] and not seat.taking then
		watch(seat, id)
	end
end

-- Late joiners take over a bot's car: first they see it drive for a moment, then the wheel is theirs.
function actions.Drive(seat: Seat)
	local id = seat.player.UserId
	if not seat.hello or not match or seat.racing or seat.taking or paid[id] then
		return
	end
	local this = match
	local car = this:freeCar(id)
	if not car then
		return
	end
	car.reserved = true
	seat.taking = true
	watch(seat, car.id)
	send(seat.player, "Match", { type = "Ready", car = car.id, delay = Config.Match.JoinDelay })
	task.wait(Config.Match.JoinDelay)
	seat.taking = false
	car.reserved = nil
	if match ~= this or this.phase == "Done" or seat.gone or car.racer.finishTime then
		return
	end
	seat.racing, seat.watching = true, nil
	seat.queue = InputQueue.new()
	local look = seat.profile or Profile.new()
	this:takeOver(car, {
		name = seat.player.DisplayName, key = id, look = Shop.look(look, seat.passes),
		getInput = function()
			return seat.queue:pop()
		end,
	})
	Analytics.event(seat.player, "RaceJoinedLate", this.raceTime)
	sendLobby()
end

function actions.Horn(seat: Seat)
	local now = os.clock()
	if not match or not seat.racing or not seat.profile or seat.profile.horn == "None" or now < seat.nextHorn then
		return
	end
	seat.nextHorn = now + Config.Horn.Cooldown
	for id, car in match.cars do
		if car.key == seat.player.UserId then
			for _, other in each(seesRace) do
				send(other.player, "Match", { type = "Horn", car = id, horn = seat.profile.horn })
			end
		end
	end
end

function actions.Leave(seat: Seat)
	if seat.watching and not seat.racing and not seat.taking and phase == "Race" then
		seat.watching = nil
		seat.focus.Position = GARAGE
		send(seat.player, "Garage")
		sendLobby()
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
		watching = nil,
		passes = {},
		nextHorn = 0,
		taking = false,
		since = os.clock(),
		queue = InputQueue.new(),
		allowAction = Validate.limiter(N.ActionsPerSecond, N.ActionBurst),
		allowInput = Validate.limiter(N.InputPacketsPerSecond, N.InputPacketBurst),
		focus = focus,
	}
	seats[player] = seat
	player:SetAttribute("Loaded", true) -- the player's machine says Hello once it sees this

	task.spawn(refreshPasses, seat)
	local result = seat.session:load(function()
		-- after leaving, keep trying only while there is pay to hand over
		return closing or seat.gone and (#seat.pending == 0 or os.clock() > seat.giveUp)
	end)
	if result == "cancelled" then
		return
	end
	seat.unsaved = result == "unsaved"
	seat.profile = seat.session.profile
	if not seat.gone then
		Analytics.event(player, "Joined", seat.profile.races)
		if seat.profile.races == 0 then
			Analytics.firstVisit(player, 1)
		end
		honour(seat)
	end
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
		if not paid[player.UserId] then
			Analytics.event(player, "RaceQuit", math.floor(match.raceTime))
		end
		match:toBot(player.UserId)
	end
	Analytics.event(player, "Left", math.floor(os.clock() - seat.since))
	Badges.forget(player)
	Boards.forget(player.UserId)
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
	task.wait(5) -- let the first players' numbers in
	while not closing do
		if Boards.refresh() then
			for _, seat in each(everyone) do
				send(seat.player, "Boards", Boards.latest)
			end
		end
		task.wait(Config.Boards.RefreshEvery)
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
