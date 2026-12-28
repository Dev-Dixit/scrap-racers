-- Which game passes a player has. Always asked from Roblox and never saved: free trials end, purchases can be
-- refunded, and a lost save must not lose a purchase.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Passes = {}

-- Asks about every pass that exists. known: { [pass name] = true }, kept where Roblox does not answer.
-- Waits for Roblox. Returns the new set and whether it differs.
function Passes.check(player, known)
	local new, changed = {}, false
	for _, pass in Config.Passes do
		if pass.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if not ok then
				warn("[Scrap Racers] Pass " .. pass.Key .. ": " .. tostring(owns))
				owns = known[pass.Key]
			end
			new[pass.Key] = owns and true or nil
			changed = changed or new[pass.Key] ~= known[pass.Key]
		end
	end
	return new, changed
end

-- fn(player, pass) after a purchase; Roblox reports the final outcome on the server
function Passes.onBought(fn)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for _, pass in Config.Passes do
			if bought and pass.Id ~= 0 and pass.Id == id then
				fn(player, pass)
			end
		end
	end)
end

return Passes
