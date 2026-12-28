-- Three short lessons in the first race: drift, nitro, ramming. Each ends when the player has done it.
-- Only watches and talks; it never touches the driving.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)
local Controls = require(script.Parent.Controls)
local Hud = require(script.Parent.Hud)

local Tutorial = {}
Tutorial.__index = Tutorial

local LESSONS = {
	{
		keyboard = "DRIFT: hold SPACE while steering through a bend. When the bar is full, let go for a boost!",
		gamepad = "DRIFT: hold RB while steering through a bend. When the bar is full, let go for a boost!",
		touch = "Hold DRIFT and steer in a bend. Bar full? Let go!",
		done = function(_, state)
			return state.boost > 0
		end,
	},
	{
		keyboard = "NITRO: hold SHIFT on a straight. Drifting fills the tank.",
		gamepad = "NITRO: hold A on a straight. Drifting fills the tank.",
		touch = "Hold NITRO on a straight. Drifting fills the tank.",
		done = function(self, state, dt)
			self.burnt += state.burning and dt or 0
			return self.burnt > Config.Tutorial.NitroTime
		end,
	},
	{
		keyboard = "RAM a rival with your nose, fast, and knock a part off. Then drive over it to take it!",
		gamepad = "RAM a rival with your nose, fast, and knock a part off. Then drive over it to take it!",
		touch = "RAM rivals to knock parts off, then grab them!",
		done = function(self)
			return self.knocked
		end,
	},
}

function Tutorial.new()
	return setmetatable({ lesson = 1, left = Config.Tutorial.StepTime, burnt = 0, knocked = false, shown = nil, over = false }, Tutorial)
end

function Tutorial:stop()
	self.over = true
	Hud.lesson(nil)
end

function Tutorial:knock()
	self.knocked = true
end

function Tutorial:update(state, dt)
	if self.over then
		return
	end
	local lesson = LESSONS[self.lesson]
	self.left -= dt
	local done = lesson.done(self, state, dt)
	if done or self.left <= 0 then
		if done then
			Audio.play("PickupPart")
			Hud.news("NICE!", nil)
		end
		self.lesson += 1
		self.left = Config.Tutorial.StepTime
		lesson = LESSONS[self.lesson]
		if not lesson then
			self:stop()
			return
		end
	end
	local text = `{self.lesson} OF {#LESSONS}   {lesson[Controls.device()]}`
	if text ~= self.shown then
		self.shown = text
		Hud.lesson(text)
	end
end

return Tutorial
