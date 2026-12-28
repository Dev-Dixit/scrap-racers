-- Reads keyboard, gamepad and touch into one input: throttle, steer, drift, nitro, reset.

local UserInputService = game:GetService("UserInputService")
local UI = require(script.Parent.Widgets)

local Controls = {}

local K = Enum.KeyCode
local input = { throttle = 0, steer = 0, drift = false, nitro = false, reset = false }
local touch = { left = false, right = false, brake = false, drift = false, nitro = false }
local keySteer = 0
local resetWanted = false
local gui, horn
local wanted = false -- a race is on, so touch buttons may show
local device = "keyboard" -- or "gamepad", "touch"
local listeners = {}

local function down(...)
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

local function padDown(key)
	return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key)
end

-- "keyboard", "gamepad" or "touch": whatever the player used last
function Controls.device()
	return device
end
-- calls fn(device) now and whenever the player switches
function Controls.onDevice(fn)
	table.insert(listeners, fn)
	fn(device)
end

local function guess(kind)
	local name = kind and kind.Name or ""
	if name:sub(1, 7) == "Gamepad" then
		return "gamepad"
	elseif name == "Touch" then
		return "touch"
	elseif name == "Keyboard" or name:sub(1, 5) == "Mouse" then
		return UserInputService.KeyboardEnabled and "keyboard" or nil -- phones report taps as mouse too
	end
	return nil
end
local function start()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "gamepad"
	end
	return "keyboard"
end
device = guess(UserInputService:GetLastInputType()) or start()

UserInputService.LastInputTypeChanged:Connect(function(kind)
	local new = guess(kind)
	if new and new ~= device then
		device = new
		Controls.show(wanted)
		for _, fn in listeners do
			fn(device)
		end
	end
end)

UserInputService.InputBegan:Connect(function(item, handled)
	if not handled and (item.KeyCode == K.R or item.KeyCode == K.ButtonY) then
		resetWanted = true
	end
end)

function Controls.read(dt)
	local steer, throttle = 0, 0
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local left = touch.left or not typing and down(K.A, K.Left) or padDown(K.DPadLeft)
	local right = touch.right or not typing and down(K.D, K.Right) or padDown(K.DPadRight)
	local want = (right and 1 or 0) - (left and 1 or 0)
	-- keys and buttons ease in, so a tap is a nudge and a hold is full lock
	local rate = (want == 0 or want * keySteer < 0) and 11 or 6
	keySteer += math.clamp(want - keySteer, -rate * dt, rate * dt)
	steer = keySteer
	if not typing then
		throttle = (down(K.W, K.Up) and 1 or 0) - (down(K.S, K.Down) and 1 or 0)
	end
	local drift = touch.drift or not typing and down(K.Space)
	local nitro = touch.nitro or not typing and down(K.LeftShift, K.RightShift, K.E)

	for _, item in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if item.KeyCode == K.Thumbstick1 and math.abs(item.Position.X) > 0.14 then
			local x = item.Position.X
			steer = math.sign(x) * ((math.abs(x) - 0.14) / 0.86) ^ 1.4
		elseif item.KeyCode == K.ButtonR2 and item.Position.Z > 0.08 then
			throttle = item.Position.Z
		elseif item.KeyCode == K.ButtonL2 and item.Position.Z > 0.08 then
			throttle = -item.Position.Z
		end
	end
	drift = drift or padDown(K.ButtonR1) or padDown(K.ButtonB)
	nitro = nitro or padDown(K.ButtonA) or padDown(K.ButtonX)

	if gui and gui.Enabled then -- phones: the car drives itself forward
		throttle = touch.brake and -1 or 1
	end
	input.throttle, input.steer, input.drift, input.nitro = throttle, math.clamp(steer, -1, 1), drift, nitro
	input.reset = resetWanted
	return input
end

-- the simulation has seen the reset request
function Controls.consumed()
	resetWanted = false
end

function Controls.release()
	for key in touch do
		touch[key] = false
	end
	keySteer, resetWanted = 0, false
end

local function pad(root, name, text, position, size, color)
	local button = UI.button({
		Name = name, Text = text, Position = position, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Plate, BackgroundTransparency = 0.35, Font = UI.Big, TextSize = 24, TextColor3 = color,
		AutoButtonColor = false, Parent = root,
	})
	button.UICorner.CornerRadius = UDim.new(0.5, 0)
	UI.stroke(color, 3).Parent = button
	local held = {}
	local function refresh()
		touch[name] = next(held) ~= nil
		button.BackgroundTransparency = touch[name] and 0.05 or 0.35
	end
	button.InputBegan:Connect(function(item)
		if item.UserInputType == Enum.UserInputType.Touch or item.UserInputType == Enum.UserInputType.MouseButton1 then
			held[item] = true
			refresh()
		end
	end)
	UserInputService.InputEnded:Connect(function(item)
		if held[item] then
			held[item] = nil
			refresh()
		end
	end)
end

function Controls.mount(parent, onHorn)
	local screen, root, scale = UI.screen("TouchControls", 5)
	gui = screen
	gui.Enabled = false
	pad(root, "left", "<", UDim2.new(0, 74, 1, -80), 116, UI.Text)
	pad(root, "right", ">", UDim2.new(0, 202, 1, -80), 116, UI.Text)
	pad(root, "drift", "DRIFT", UDim2.new(1, -78, 1, -78), 120, UI.Gold)
	pad(root, "nitro", "NITRO", UDim2.new(1, -196, 1, -62), 96, UI.Good)
	pad(root, "brake", "BRAKE", UDim2.new(1, -62, 1, -186), 80, UI.Bad)
	local again = UI.button({
		Text = "RESET", Font = UI.Big, TextSize = 18, Size = UDim2.fromOffset(78, 42), Position = UDim2.new(1, -234, 1, -164),
		BackgroundColor3 = UI.Plate, BackgroundTransparency = 0.35, Parent = root,
	}, function()
		resetWanted = true
	end)
	UI.stroke(UI.Muted, 2).Parent = again
	horn = UI.button({
		Name = "Horn", Text = "HORN", Font = UI.Big, TextSize = 18, Size = UDim2.fromOffset(78, 42), Position = UDim2.new(1, -322, 1, -164),
		BackgroundColor3 = UI.Plate, BackgroundTransparency = 0.35, Visible = false, Parent = root,
	}, onHorn)
	UI.stroke(UI.Gold, 2).Parent = horn
	gui.Parent = parent
	return root, scale
end

function Controls.layout() end

-- the horn button is only there for cars that have one
function Controls.hasHorn(on)
	horn.Visible = on
end

function Controls.show(on)
	wanted = on
	gui.Enabled = on and device == "touch"
	Controls.release()
end

return Controls
