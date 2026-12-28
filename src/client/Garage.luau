-- The garage: shop, waiting list and the race button. Also the results screen.

local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Levels = require(Shared.Levels)
local PartCatalog = require(Shared.PartCatalog)
local Shop = require(Shared.Shop)
local Audio = require(script.Parent.Audio)
local UI = require(script.Parent.Widgets)

local Garage = { ResultsWidth = 760 }
local V2, U = Vector2.new, UDim2.new
local make, label = UI.make, UI.label

local e = {}
local act -- sends an action to the server
local profile
local tab = "Paint"
local ready = false
local tiles = {}
local order = {} -- the tiles' buttons, as shown
local boards = { wins = {}, laps = {} }
local running = {} -- what may be done while a race is on: { join, watch }
local pad = false -- a gamepad is in use

local TABS = {
	{ "Paint", "PAINT" }, { "Trail", "TRAILS" }, { "Extra", "EXTRAS" }, { "Part", "PARTS" }, { "Goals", "GOALS" }, { "Top", "TOP" },
}
local EXTRAS = { "Topper", "Finish", "Horn" } -- share one page
local PAGES = { Goals = true, Top = true, Robux = true } -- text instead of tiles
local goals = {}
local passes = {}
local prices = {} -- button texts by pass, from Roblox

-- { kind, item } for every tile of a page
local function itemsFor(page)
	local list = {}
	if page ~= "Part" then
		for _, kind in page == "Extra" and EXTRAS or { page } do
			for _, item in Shop.items(kind, passes) do
				table.insert(list, { kind, item })
			end
		end
		return list
	end
	table.insert(list, { page, { Id = "None", Name = "Bare buggy", Price = 0, Hint = "Find it all on the track" } })
	for _, id in PartCatalog.Ids do
		local info = PartCatalog.Parts[id]
		table.insert(list, { page, { Id = id, Name = info.Name, Price = Config.Shop.StartPartPrice[id], Hint = info.Hint, Part = true } })
	end
	return list
end

local function refreshTiles()
	if PAGES[tab] then
		tiles = {}
	end
	if not profile then
		for _, tile in tiles do
			tile.state.Text = "..."
		end
		return
	end
	local level = Levels.of(profile.xp)
	for _, tile in tiles do
		local id = tile.id
		local worn = Shop.worn(profile, passes, tile.kind)
		local has = Shop.owns(profile, passes, tile.kind, id) or tab == "Part" and id == "None"
		local on = worn == id or tab == "Part" and id == "None" and worn == ""
		tile.owned = has
		local locked = not has and tile.level > level
		tile.state.Text = on and "FITTED" or has and "FIT" or locked and `Level {tile.level}` or `{tile.price} scrap`
		tile.state.TextColor3 = on and UI.Good or has and UI.Text or locked and UI.Muted or profile.scrap >= tile.price and UI.Gold or UI.Bad
		tile.stroke.Color = on and UI.Good or UI.Edge
	end
	e.scrap.Text = `{profile.scrap} SCRAP`
	e.record.Text = `Level {level}   {profile.races} races   {profile.wins} wins   {profile.steals} parts stolen   best lap {UI.time(profile.bestLap)}`
end

local function refreshHint()
	e.hint.Text = pad and "LB / RB pages     A choose     X race"
		or tab == "Top" and "All-time best of every server."
		or tab == "Robux" and "Looks only. Nothing here makes you faster."
		or tab == "Goals" and "New goals daily. Finish a race to bank them."
		or tab == "Part" and "Start every race with one part already bolted on."
		or "Looks only. Rivals will still ram you."
end

-- Gamepad: shows the selection box in the garage only. In a race A is nitro and must not press buttons.
local function focus()
	local open = pad and e.gui.Enabled and not e.results.Visible
	if not open then
		GuiService.SelectedObject = nil
	elseif not GuiService.SelectedObject or not GuiService.SelectedObject:IsDescendantOf(e.gui) then
		GuiService.SelectedObject = order[1] or e.go
	end
end

-- Ways through the garage: tabs on top, tiles below, the race button to the right of everything.
local function link(columns)
	local first = e.tabs[tab]
	for i, button in order do
		local last = i % columns == 0 or i == #order
		button.NextSelectionLeft = (i - 1) % columns > 0 and order[i - 1] or nil
		button.NextSelectionRight = last and e.go or order[i + 1]
		button.NextSelectionUp = i <= columns and first or order[i - columns]
		button.NextSelectionDown = order[i + columns]
	end
	for i, t in TABS do
		local button = e.tabs[t[1]]
		button.NextSelectionLeft = TABS[i - 1] and e.tabs[TABS[i - 1][1]] or nil
		button.NextSelectionRight = TABS[i + 1] and e.tabs[TABS[i + 1][1]] or e.go
		button.NextSelectionDown = order[1]
	end
	e.go.NextSelectionLeft = order[1] or first
end

-- the leaderboards take the place of the tiles
local function showBoards()
	e.top:ClearAllChildren()
	for i, column in { { "MOST WINS", boards.wins, tostring }, { "FASTEST LAP", boards.laps, UI.time } } do
		local x = (i - 1) * 196
		label({ Text = column[1], Font = UI.Big, TextSize = 24, TextColor3 = UI.Gold, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(186, 26), Parent = e.top })
		if #column[2] == 0 then
			label({ Text = "Nobody yet", TextSize = 14, TextColor3 = UI.Muted, Position = UDim2.fromOffset(x, 30), Size = UDim2.fromOffset(186, 20), Parent = e.top })
		end
		for place, entry in column[2] do
			local y = 6 + place * 24
			local color = place == 1 and UI.Accent or UI.Text
			label({ Text = place .. ". " .. entry.name, TextSize = 14, TextColor3 = color, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(122, 20), Parent = e.top })
			label({ Text = column[3](entry.value), TextSize = 14, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(x + 118, y), Size = UDim2.fromOffset(68, 20), Parent = e.top })
		end
	end
	e.top.CanvasSize = UDim2.fromOffset(0, 10 + 24 * (1 + math.max(#boards.wins, #boards.laps)))
end

-- driver level and today's goals
local function showGoals()
	e.top:ClearAllChildren()
	local function bar(y, share, color)
		make("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(382, 12), BackgroundColor3 = UI.Raised, Parent = e.top }, {
			UI.corner(5),
			make("Frame", { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1), BackgroundColor3 = color }, { UI.corner(5) }),
		})
	end
	local function text(y, left, right, color, size)
		label({ Text = left, TextSize = size or 14, Font = size and UI.Big or UI.Body, TextColor3 = color, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(270, 26), Parent = e.top })
		label({ Text = right, TextSize = 14, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(262, y), Size = UDim2.fromOffset(120, 26), Parent = e.top })
	end
	local level, into, need = Levels.of(profile and profile.xp or 0)
	text(0, `DRIVER LEVEL {level}`, need and `{into} / {need}` or "Top level!", UI.Gold, 24)
	bar(30, need and into / need or 1, UI.Gold)
	for i, goal in goals do
		local y, done = 8 + i * 50, goal.have >= goal.need
		text(y, goal.text, done and "DONE" or `{math.floor(goal.have)} / {goal.need}   +{goal.pay}`, done and UI.Good or UI.Text)
		bar(y + 26, goal.have / goal.need, done and UI.Good or UI.Accent)
	end
	e.top.CanvasSize = UDim2.fromOffset(0, 66 + #goals * 50)
end

local KIND = { Paint = "Paint", Trail = "Trail", Topper = "Roof", Finish = "Finish effect" }

-- a colour or a small model
local function picture(kind, item, props)
	if kind == "Topper" then
		UI.topperIcon(item.Id, props)
		return
	end
	local swatch = make("Frame", { BackgroundColor3 = Color3.fromRGB(item.Color[1], item.Color[2], item.Color[3]) }, { UI.corner(6) })
	if item.Second then
		make("Frame", {
			Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale(0.5, 0), Parent = swatch,
			BackgroundColor3 = Color3.fromRGB(item.Second[1], item.Second[2], item.Second[3]),
		}, { UI.corner(6) })
	end
	for key, value in props do
		swatch[key] = value
	end
end

-- Asks Roblox for the price this player pays; ours in Config may be out of date.
local function askPrice(pass, button)
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(pass.Id, Enum.InfoType.GamePass)
		end)
		if ok and info then
			prices[pass.Key] = info.IsForSale and info.PriceInRobux and `{info.PriceInRobux} Robux` or "Not on sale"
			if button.Parent then
				button.Text = prices[pass.Key]
			end
		end
	end)
end

-- the passes, each with everything that is in it
local function showPasses()
	e.top:ClearAllChildren()
	local y = 0
	for i, pass in Shop.passes() do
		local has = passes[pass.Key]
		label({ Text = pass.Name, Font = UI.Big, TextSize = 26, TextColor3 = UI.Gold, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(240, 36), Parent = e.top })
		order[i] = UI.button({
			Name = "Pass" .. pass.Key, Text = has and "YOURS" or prices[pass.Key] or "See price", TextSize = 15, Position = UDim2.fromOffset(252, y), Size = UDim2.fromOffset(126, 36),
			BackgroundColor3 = has and UI.Raised or UI.Good, TextColor3 = has and UI.Good or UI.Plate, Parent = e.top,
		}, function()
			Audio.play("Click")
			if not passes[pass.Key] then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, pass.Id)
			end
		end)
		if not has and not prices[pass.Key] then
			askPrice(pass, order[i])
		end
		y += 42
		local inside = Shop.inside(pass.Key)
		if pass.GoldName then
			table.insert(inside, { "Name", { Name = "Gold name" } })
		end
		for n, entry in inside do
			local x, top = (n - 1) % 3 * 128, y + (n - 1) // 3 * 90
			if entry[1] == "Name" then
				label({ Text = "[12] You", TextSize = 16, TextColor3 = UI.Gold, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x, top), Size = UDim2.fromOffset(122, 44), Parent = e.top })
			else
				picture(entry[1], entry[2], { Position = UDim2.fromOffset(x + 4, top), Size = UDim2.fromOffset(114, 44), Parent = e.top })
			end
			label({ Text = entry[2].Name, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x, top + 46), Size = UDim2.fromOffset(122, 18), Parent = e.top })
			label({ Text = KIND[entry[1]] or "Name tag", TextSize = 14, TextColor3 = UI.Muted, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(x, top + 64), Size = UDim2.fromOffset(122, 18), Parent = e.top })
		end
		y += math.ceil(#inside / 3) * 90 + 14
	end
	e.top.CanvasSize = UDim2.fromOffset(0, y)
end

local function openTab(kind)
	tab = kind
	for name, button in e.tabs do
		button.BackgroundColor3 = name == kind and UI.Accent or UI.Raised
		button.TextColor3 = name == kind and UI.Plate or UI.Text
	end
	for _, child in e.grid:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	tiles = {}
	-- parts have a line of explanation and need wider tiles
	e.cells.CellSize = kind == "Part" and UDim2.fromOffset(188, 142) or UDim2.fromOffset(122, 112)
	e.grid.CanvasPosition = Vector2.zero
	refreshHint()
	table.clear(order)
	e.grid.Visible, e.top.Visible = not PAGES[kind], PAGES[kind] == true
	if kind == "Top" then
		showBoards()
	elseif kind == "Goals" then
		showGoals()
	elseif kind == "Robux" then
		showPasses()
	end
	for i, entry in PAGES[kind] and {} or itemsFor(kind) do
		local sort, item = entry[1], entry[2]
		local tile = { id = item.Id, kind = sort, price = item.Price, level = item.Level or 1 }
		local button = UI.button({ LayoutOrder = i, BackgroundColor3 = UI.Raised, Parent = e.grid }, function()
			Audio.play("Click")
			if sort == "Horn" and item.Id ~= "None" then
				Audio.play("Horn" .. item.Id) -- listen before you pay
			end
			act(tile.owned and "Equip" or "Buy", sort, item.Id)
		end)
		order[i] = button
		tile.stroke = UI.stroke(UI.Edge, 2)
		tile.stroke.Parent = button
		if item.Part then
			UI.partIcon(item.Id, { Size = U(1, -8, 0, 58), Position = U(0, 4, 0, 4), Parent = button })
		elseif sort == "Topper" and item.Id ~= "None" then
			UI.topperIcon(item.Id, { Size = U(1, -8, 0, 60), Position = U(0, 4, 0, 4), Parent = button })
		elseif item.Color then
			picture(sort, item, { Size = U(1, -20, 0, 48), Position = U(0, 10, 0, 10), Parent = button })
		end
		if sort == "Horn" or sort == "Finish" then
			label({ Text = sort:upper(), TextSize = 14, BackgroundTransparency = 0.15, BackgroundColor3 = UI.Plate, TextXAlignment = Enum.TextXAlignment.Center, Position = U(0.5, -34, 0, 24), Size = UDim2.fromOffset(68, 20), Parent = button })
		end
		label({ Text = item.Name, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = U(0, 2, 0, 66), Size = U(1, -4, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = button })
		if item.Hint then
			label({ Text = item.Hint, TextSize = 14, Font = Enum.Font.Gotham, TextWrapped = true, TextColor3 = UI.Muted, TextXAlignment = Enum.TextXAlignment.Center, Position = U(0, 5, 0, 84), Size = U(1, -10, 0, 32), Parent = button })
		end
		tile.state = label({ Text = "", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, Position = U(0, 0, 1, -22), Size = U(1, 0, 0, 18), Parent = button })
		table.insert(tiles, tile)
	end
	refreshTiles()
	link(kind == "Robux" and 1 or kind == "Part" and 2 or 3)
	if pad and e.gui.Enabled then
		GuiService.SelectedObject = order[1] or e.tabs[kind]
	end
end

local function race()
	if e.locked or not e.gui.Enabled or e.results.Visible then
		return
	end
	Audio.play("Click")
	if running.watch then
		if running.join then
			act("Drive")
		else
			act("Watch", 1)
		end
		return
	end
	act("Ready", not ready)
end

local function turnPage(by)
	for i, t in TABS do
		if t[1] == tab then
			Audio.play("Click")
			openTab(TABS[(i - 1 + by) % #TABS + 1][1])
			return
		end
	end
end
UserInputService.InputBegan:Connect(function(item, handled)
	if handled or not e.gui or not e.gui.Enabled or e.results.Visible then
		return
	end
	if item.KeyCode == Enum.KeyCode.ButtonX then
		race()
	elseif item.KeyCode == Enum.KeyCode.ButtonL1 then
		turnPage(-1)
	elseif item.KeyCode == Enum.KeyCode.ButtonR1 then
		turnPage(1)
	end
end)

function Garage.device(device)
	pad = device == "gamepad"
	refreshHint()
	focus()
end

function Garage.mount(parent, send)
	act = send
	local gui, root, scale = UI.screen("Garage", 3)
	e.gui, e.root = gui, root
	e.title = label({ Font = UI.Big, TextSize = 64, Text = "SCRAP RACERS", TextColor3 = UI.Accent, TextStrokeTransparency = 0.3, Position = U(0, 26, 0, 10), Size = UDim2.fromOffset(460, 66), Parent = root })

	e.shop = UI.plate({ Position = U(0, 24, 0, 84), Size = U(0, 416, 1, -108), Parent = root })
	e.tabs = {}
	if #Shop.passes() > 0 then
		table.insert(TABS, { "Robux", "ROBUX" })
	end
	local letters, x = 0, 11 -- long words get wider tabs
	for _, t in TABS do
		letters += #t[2] + 2
	end
	for _, t in TABS do
		local wide = math.floor((397 - #TABS * 3) * (#t[2] + 2) / letters)
		e.tabs[t[1]] = UI.button({ Text = t[2], Font = UI.Big, TextSize = 19, Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(wide, 40), Parent = e.shop }, function()
			Audio.play("Click")
			openTab(t[1])
		end)
		x += wide + 3
	end
	e.hint = label({ TextSize = 14, TextColor3 = UI.Muted, Position = U(0, 14, 0, 58), Size = U(1, -28, 0, 18), Parent = e.shop })
	e.grid = make("ScrollingFrame", {
		BackgroundTransparency = 1, Position = U(0, 10, 0, 82), Size = U(1, -16, 1, -118), ScrollBarThickness = 5, ScrollBarImageColor3 = UI.Edge,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = e.shop,
	}, {
		make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3) }),
	})
	e.top = make("ScrollingFrame", {
		BackgroundTransparency = 1, Position = U(0, 14, 0, 86), Size = U(1, -20, 1, -122), ScrollBarThickness = 5, ScrollBarImageColor3 = UI.Edge, CanvasSize = UDim2.new(), Visible = false, Parent = e.shop,
	})
	e.cells = make("UIGridLayout", { CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = e.grid })
	e.message = label({ TextSize = 14, TextColor3 = UI.Gold, Position = U(0, 14, 1, -30), Size = U(1, -28, 0, 20), Text = "", Parent = e.shop })

	local purse = UI.plate({ AnchorPoint = V2(1, 0), Position = U(1, -24, 0, 14), Size = UDim2.fromOffset(230, 50), Parent = root })
	e.scrap = label({ Font = UI.Big, TextSize = 32, TextColor3 = UI.Gold, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Text = "", Parent = purse })
	e.record = label({ TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, AnchorPoint = V2(1, 0), Position = U(1, -26, 0, 70), Size = UDim2.fromOffset(560, 18), Text = "", Parent = root })

	local list = UI.plate({ AnchorPoint = V2(1, 1), Size = UDim2.fromOffset(290, 60), Parent = root })
	e.list = list
	e.status = label({ TextSize = 14, TextWrapped = true, TextColor3 = UI.Muted, Position = UDim2.fromOffset(12, 6), Size = U(1, -24, 0, 36), Text = "Opening the garage...", Parent = list })
	e.go = UI.button({
		AnchorPoint = V2(1, 1), Position = U(1, -24, 1, -24), Size = UDim2.fromOffset(290, 82), Font = UI.Big, TextSize = 52,
		Text = "RACE!", BackgroundColor3 = UI.Accent, TextColor3 = UI.Plate, Parent = root,
	}, race)
	UI.stroke(UI.Gold, 3).Parent = e.go
	-- beside the big button while a race is running
	e.see = UI.button({ Name = "Watch", AnchorPoint = V2(1, 1), Font = UI.Big, TextSize = 28, Text = "WATCH", Visible = false, Parent = root }, function()
		Audio.play("Click")
		act("Watch", 1)
	end)
	UI.stroke(UI.Edge, 2).Parent = e.see
	e.daily = UI.button({ Name = "Daily", AnchorPoint = V2(1, 0), Font = UI.Big, TextSize = 22, BackgroundColor3 = UI.Good, TextColor3 = UI.Plate, Visible = false, Parent = root }, function()
		e.daily.Visible, e.offer = false, nil
		focus()
		act("Daily")
	end)

	-- results
	e.results = UI.plate({ AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(Garage.ResultsWidth, 476), Visible = false, Parent = root })
	e.results.BackgroundTransparency = 0.05
	e.headline = label({ Font = UI.Big, TextSize = 52, Position = U(0, 24, 0, 10), Size = U(1, -48, 0, 56), Text = "", Parent = e.results })
	e.table_ = make("Frame", { BackgroundTransparency = 1, Position = U(0, 20, 0, 74), Size = UDim2.fromOffset(460, 380), Parent = e.results })
	e.pay = make("Frame", { BackgroundTransparency = 1, Position = U(0, 504, 0, 74), Size = UDim2.fromOffset(236, 380), Parent = e.results })

	gui.Parent = parent
	openTab("Paint")
	return root, scale
end

-- compact: phones. The list sits above the button instead of beside it, the results use small rows.
function Garage.layout(compact)
	e.compact = compact
	e.title.Visible = not compact and not e.results.Visible
	e.shop.Position = compact and U(0, 12, 0, 8) or U(0, 24, 0, 84)
	e.shop.Size = U(0, 416, 1, compact and -16 or -108)
	e.list.Position = compact and U(1, -12, 1, -90) or U(1, -326, 1, -24)
	local right, low, tall = compact and -12 or -24, compact and -8 or -24, compact and 74 or 82
	local both = running.watch and running.join and not e.results.Visible
	e.see.Visible = both == true
	e.see.Position, e.see.Size = U(1, right, 1, low), UDim2.fromOffset(104, tall)
	e.go.Position = U(1, both and right - 112 or right, 1, low)
	e.go.Size = UDim2.fromOffset(both and 178 or 290, tall)
	e.go.TextSize = both and 36 or 52
	e.go.NextSelectionRight = both and e.see or nil
	e.see.NextSelectionLeft = e.go
	e.go.NextSelectionUp = e.offer and e.daily or nil
	e.daily.NextSelectionDown = e.go
	e.daily.NextSelectionLeft = e.tabs.Top
	e.daily.Position = U(1, right, 0, compact and 68 or 94)
	e.daily.Size = UDim2.fromOffset(230, 40)
	e.daily.Visible = e.offer ~= nil and not e.results.Visible
	e.record.Visible = not compact and not e.results.Visible
	-- on large screens the results leave room for chat on the left
	e.results.AnchorPoint = compact and V2(0.5, 0.5) or V2(1, 0.5)
	e.results.Position = compact and UDim2.fromScale(0.5, 0.5) or U(1, -24, 0.5, 0)
	e.results.Size = UDim2.fromOffset(Garage.ResultsWidth, compact and 368 or 476)
	e.headline.TextSize = compact and 34 or 52
	e.headline.Position = U(0, 24, 0, compact and 2 or 10)
	e.headline.Size = U(1, -48, 0, compact and 40 or 56)
	e.table_.Position = U(0, 20, 0, compact and 42 or 74)
	e.table_.Size = U(0, 460, 1, compact and -48 or -90)
	e.pay.Position = U(0, 504, 0, compact and 42 or 74)
	e.pay.Size = U(0, 236, 1, compact and -48 or -90)
end

function Garage.setProfile(new)
	profile = new
	refreshTiles()
	if tab == "Goals" then
		showGoals()
	end
end

-- state: "loading" (nothing about the player is known yet), "ready", or "off" (Studio without saves)
function Garage.saving(state)
	if state == "loading" then
		e.scrap.Text = "LOADING SAVE"
		e.record.Text = "Your save is loading. You can race; your pay is added when it arrives."
		Garage.message(true, "Your save is loading. The shop opens when it is here.")
	elseif state == "off" then
		Garage.message(false, "Studio test: nothing is saved.")
	else
		Garage.message(true, "")
	end
end

function Garage.message(good, text)
	e.message.Text = text
	e.message.TextColor3 = good and UI.Good or UI.Bad
end

-- offer: { ready, amount, streak }
function Garage.daily(offer)
	e.offer = offer.ready and offer or nil
	e.daily.Text = `DAILY +{offer.amount}  (day {offer.streak})`
	Garage.layout(e.compact)
end

function Garage.passes(new)
	passes = new
	openTab(tab) -- new looks may have joined the page
end

function Garage.goals(new)
	goals = new
	if tab == "Goals" then
		showGoals()
	end
end

-- opens any page
function Garage.open(page)
	openTab(page)
end

function Garage.boards(new)
	boards = new
	if tab == "Top" then
		showBoards()
	end
end

function Garage.lobby(info, myId)
	for _, child in e.list:GetChildren() do
		if child.Name == "Row" then
			child:Destroy()
		end
	end
	ready = false
	local mine = 0
	for i, p in info.players do
		if p.id == myId then -- names are not unique
			ready, mine = p.ready, i
		end
		label({
			Name = "Row", TextSize = 14, Size = U(0.5, -16, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd,
			Position = U((i - 1) % 2 * 0.5, 12, 0, 44 + (i - 1) // 2 * 21), -- two columns
			Text = (p.ready and "[ready] " or p.racing and "[racing] " or "") .. (p.level and `[{p.level}] ` or "") .. p.name,
			TextColor3 = p.ready and UI.Good or p.racing and UI.Accent or UI.Text, Parent = e.list,
		})
	end
	e.list.Size = UDim2.fromOffset(290, 52 + math.ceil(#info.players / 2) * 21)
	local waiting = info.phase ~= "Lobby"
	running = { watch = info.watch, join = info.join }
	e.locked = info.loading or waiting and not info.watch or mine == 0
	if info.loading then
		e.status.Text = "Bolting the canyon together..."
	elseif waiting then
		e.status.Text = info.join and "A race is running. Take over a bot's car, or watch." or "A race is running. You are in the next one."
	elseif info.time then
		e.status.Text = `Race starts in {info.time} s, or as soon as everyone is ready.`
	else
		e.status.Text = "Seven bots are warming up. Start whenever you like."
	end
	e.go.Text = info.loading and "LOADING" or info.join and "JOIN IN" or info.watch and "WATCH" or waiting and "WAIT..." or ready and "READY!" or "RACE!"
	e.go.BackgroundColor3 = e.locked and UI.Raised or ready and UI.Good or UI.Accent
	Garage.layout(e.compact)
end

function Garage.show(on)
	e.gui.Enabled = on
	e.results.Visible = false
	for _, child in e.root:GetChildren() do
		if child:IsA("GuiObject") and child ~= e.results then
			child.Visible = true
		end
	end
	Garage.layout(e.compact)
	focus()
end

function Garage.showResults(rows, reward, myKey)
	Garage.show(true)
	for _, child in e.root:GetChildren() do
		if child:IsA("GuiObject") then
			child.Visible = child == e.results
		end
	end
	focus()
	e.table_:ClearAllChildren()
	e.pay:ClearAllChildren()
	local columns = { { 0, 40 }, { 44, 180 }, { 226, 90 }, { 318, 88 }, { 408, 52 } }
	local tall = e.compact and 35 or 41
	local function row(line, cells, color, back)
		local frame = make("Frame", { Position = UDim2.fromOffset(0, line * tall), Size = U(1, 0, 0, tall - 5), BackgroundColor3 = UI.Raised, BackgroundTransparency = back, Parent = e.table_ }, { UI.corner(5) })
		for i, text in cells do
			label({ Text = text, TextSize = 15, TextColor3 = color, Position = UDim2.fromOffset(columns[i][1] + 10, 0), Size = U(0, columns[i][2] - 6, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = frame })
		end
	end
	row(0, { "#", "DRIVER", "TIME", "BEST LAP", "STOLE" }, UI.Muted, 1)
	local headline = "RACE OVER"
	for i, r in rows do
		local me = r.key == myKey
		if me then
			headline = i == 1 and "YOU WON!" or r.finished and `YOU CAME {UI.place(i):upper()}` or "OUT OF TIME"
		end
		row(i, {
			tostring(i), r.name, r.finished and UI.time(r.time) or "-", (r.bestLap and UI.time(r.bestLap) or "-") .. (r.fastest and " *" or ""), tostring(r.steals),
		}, me and UI.Accent or r.human and UI.Good or UI.Text, me and 0 or 0.5)
	end
	e.headline.Text = headline .. (reward and reward.levelUp and `   LEVEL {reward.levelUp}!` or "")
	e.headline.TextColor3 = headline == "YOU WON!" and UI.Gold or UI.Text
	label({ Text = "PAYDAY", Font = UI.Big, TextSize = 30, TextColor3 = UI.Gold, Size = U(1, 0, 0, 36), Parent = e.pay })
	local y = 44
	local function line(name, amount, color, size)
		label({ Text = name, TextSize = size, Position = UDim2.fromOffset(0, y), Size = U(1, -60, 0, 24), TextColor3 = color, Parent = e.pay })
		label({ Text = "+" .. amount, TextSize = size, Position = UDim2.fromOffset(0, y), Size = U(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color, Parent = e.pay })
		y += size + 14
	end
	if not reward then
		label({ Text = "Race to earn scrap!", TextSize = 15, TextColor3 = UI.Muted, Position = U(0, 0, 0, y), Size = U(1, 0, 0, 20), Parent = e.pay })
	else
		for _, item in reward.lines do
			line(item.label, item.amount, UI.Text, 15)
		end
		y += 8
		line("Scrap earned", reward.total, UI.Gold, 20)
	end
	label({ Text = "Back to the garage in a moment", TextSize = 14, TextColor3 = UI.Muted, Position = U(0, 0, 1, -22), Size = U(1, 0, 0, 18), Parent = e.pay })
end

return Garage
