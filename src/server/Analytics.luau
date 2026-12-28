-- Reports what players do to Roblox's own analytics (Creator Hub > Analytics > Custom, Economy, Funnels).
-- A failed report never disturbs the game.

local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

local function report(fn)
	local ok, problem = pcall(fn)
	if not ok then
		warn("[Scrap Racers] Analytics: " .. tostring(problem))
	end
end

function Analytics.event(player, name, value)
	report(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

-- the first visit, step by step; Roblox counts each step once per player
local STEPS = { "Joined", "First race started", "First race finished", "First purchase" }
function Analytics.firstVisit(player, step)
	report(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, STEPS[step])
	end)
end

function Analytics.earned(player, amount, balance, timed, what)
	if amount <= 0 then
		return
	end
	local kind = timed and Enum.AnalyticsEconomyTransactionType.TimedReward or Enum.AnalyticsEconomyTransactionType.Gameplay
	report(function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Scrap", amount, balance, kind.Name, what)
	end)
end

function Analytics.spent(player, amount, balance, what)
	if amount <= 0 then
		return
	end
	report(function()
		AnalyticsService:LogEconomyEvent(
			player, Enum.AnalyticsEconomyFlowType.Sink, "Scrap", amount, balance, Enum.AnalyticsEconomyTransactionType.Shop.Name, what
		)
	end)
end

return Analytics
