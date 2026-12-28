-- What can be bought, and where a profile keeps it. Used by the server's rules and by the garage.

local Config = require(script.Parent.Config)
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

-- everything on the shelf, without horns that have no sound yet
function Shop.items(kind)
	local list = {}
	for _, item in Config.Shop[kind] do
		if Shop.ready(kind, item.Id) then
			table.insert(list, item)
		end
	end
	return (kind ~= "Horn" or #list > 1) and list or {}
end

return Shop
