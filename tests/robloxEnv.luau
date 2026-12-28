-- Extra Roblox globals for tests that build Instances outside Roblox.
local roblox = require("@lune/roblox")

local RandomStub = {}
RandomStub.__index = RandomStub
function RandomStub.new(seed)
	return setmetatable({ s = (seed or 1) * 7919 % 2147483647 }, RandomStub)
end
function RandomStub:NextNumber(a, b)
	self.s = (self.s * 48271 + 11) % 2147483647
	local f = self.s / 2147483647
	return a and a + (b - a) * f or f
end
function RandomStub:NextInteger(a, b)
	return math.min(b, a + math.floor(self:NextNumber() * (b - a + 1)))
end

return {
	Instance = roblox.Instance, Region3 = roblox.Region3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
	Vector2 = roblox.Vector2, Random = RandomStub, ColorSequence = roblox.ColorSequence,
	NumberSequence = roblox.NumberSequence, NumberRange = roblox.NumberRange, Rect = roblox.Rect,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	Font = roblox.Font,
}
