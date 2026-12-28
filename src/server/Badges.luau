-- Gives badges by the rules in Config.Badges. A badge whose Id is 0 does not exist yet and is skipped;
-- players who already earned it receive it once the Id is filled in.

local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Badges = {}
local handled = {} -- [userId][badge id] = true, for this server

local function earned(badge, profile)
	local value = profile[badge.Stat]
	if badge.AtMost then
		return value > 0 and value <= badge.AtMost
	end
	return value >= badge.AtLeast
end

function Badges.check(player, profile)
	local done = handled[player.UserId] or {}
	handled[player.UserId] = done
	for _, badge in Config.Badges do
		if badge.Id ~= 0 and not done[badge.Id] and earned(badge, profile) then
			done[badge.Id] = true
			task.spawn(function()
				local ok, problem = pcall(function()
					if not BadgeService:UserHasBadgeAsync(player.UserId, badge.Id) then
						BadgeService:AwardBadgeAsync(player.UserId, badge.Id)
					end
				end)
				if not ok then
					done[badge.Id] = nil -- try again after the next race
					warn("[Scrap Racers] Badge " .. badge.Name .. ": " .. tostring(problem))
				end
			end)
		end
	end
end

function Badges.forget(player)
	handled[player.UserId] = nil
end

return Badges
