-- What can be bought, and where a profile keeps it. Used by the server's rules and by the garage.

local Config = require(script.Parent.Config)
local Levels = require(script.Parent.Levels)
local PartCatalog = require(script.Parent.PartCatalog)
local Sounds = require(script.Parent.Sounds)

local Shop = {}

-- kind = { field with everything owned, field with what is fitted, what everybody owns }
Shop.Fields = {
	Paint = { "paints", "paint", "Rust" },
	Trail = { "trails", "trail", "None" },
	Topper = { "toppers", "topper", "None" },
	Finish = { "finishes", "finish", "None" },
	Horn = { "horns", "horn", "None" },
	Part = { "parts", "part", nil },
}

-- a horn without a sound is not worth scrap: it stays out of the shop until Sounds.luau has one
function Shop.ready(kind, id)
	if kind ~= "Horn" or id == "None" then
		return true
	end
	local sound = Sounds["Horn" .. id]
	return sound ~= nil and sound ~= ""
end

-- the item, or nil: { Id, Name, Price, Level, ... }
function Shop.find(kind, id)
	if kind == "Part" then
		return PartCatalog.Parts[id] and { Id = id, Price = Config.Shop.StartPartPrice[id] } or nil
	end
	for _, item in Shop.Fields[kind] and Config.Shop[kind] or {} do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-- passes: { [pass name] = true }, straight from Roblox
function Shop.owns(profile, passes, kind, id)
	local item, field = Shop.find(kind, id), Shop.Fields[kind]
	if not item or not field then
		return false
	elseif item.Pass then
		return passes[item.Pass] == true
	end
	return profile[field[1]][id] == true
end

-- What shows on the car. A look from a pass that ran out stays chosen, but shows as the plain one.
function Shop.worn(profile, passes, kind)
	local field = Shop.Fields[kind]
	local id = profile[field[2]]
	return Shop.owns(profile, passes, kind, id) and id or field[3] or ""
end

-- how others see this driver
function Shop.look(profile, passes)
	local look = { level = (Levels.of(profile.xp)) }
	for _, kind in { "Paint", "Trail", "Topper", "Finish", "Horn" } do
		look[Shop.Fields[kind][2]] = Shop.worn(profile, passes, kind)
	end
	for _, pass in Config.Passes do
		if pass.GoldName and passes[pass.Key] then
			look.gold = true
		end
	end
	return look
end

-- the passes that exist
function Shop.passes()
	local list = {}
	for _, pass in Config.Passes do
		if pass.Id ~= 0 then
			table.insert(list, pass)
		end
	end
	return list
end

-- { kind, item } for everything in a pass
function Shop.inside(key)
	local list = {}
	for _, kind in { "Paint", "Trail", "Topper", "Finish" } do
		for _, item in Config.Shop[kind] do
			if item.Pass == key then
				table.insert(list, { kind, item })
			end
		end
	end
	return list
end

-- everything on the shelf, without horns that have no sound yet and looks from passes the player lacks
function Shop.items(kind, passes)
	local list = {}
	for _, item in Config.Shop[kind] do
		if Shop.ready(kind, item.Id) and (not item.Pass or passes and passes[item.Pass]) then
			table.insert(list, item)
		end
	end
	return (kind ~= "Horn" or #list > 1) and list or {}
end

return Shop
