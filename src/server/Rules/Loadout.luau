-- Adding, stealing and losing car parts. Pure logic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PartCatalog = require(ReplicatedStorage.Shared.PartCatalog)

local Loadout = {}

-- A random part for one of the empty slots, or nil when the car is full.
function Loadout.randomPart(loadout, random)
	local empty = {}
	for _, slot in PartCatalog.Slots do
		if not loadout[slot] then
			table.insert(empty, slot)
		end
	end
	if #empty == 0 then
		return nil
	end
	local slot = empty[math.floor(random() * #empty) + 1]
	local choices = PartCatalog.BySlot[slot]
	return choices[math.floor(random() * #choices) + 1]
end

-- Fits a part and returns whatever was in that slot before.
function Loadout.fit(loadout, id)
	local slot = PartCatalog.Parts[id].Slot
	local old = loadout[slot]
	loadout[slot] = id
	return old
end

-- Knocks one part off. Armour takes the blow first. Returns the lost part or nil.
function Loadout.knockOff(loadout, random)
	if loadout.Back == "Armour" then
		loadout.Back = nil
		return "Armour"
	end
	local filled = {}
	for _, slot in PartCatalog.Slots do
		if loadout[slot] then
			table.insert(filled, slot)
		end
	end
	if #filled == 0 then
		return nil
	end
	local slot = filled[math.floor(random() * #filled) + 1]
	local id = loadout[slot]
	loadout[slot] = nil
	return id
end

return Loadout
