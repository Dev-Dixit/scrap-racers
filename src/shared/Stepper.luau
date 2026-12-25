-- Advances all cars by one step and resolves bumps. Used by the server and by client prediction.
-- cars: array of { state, input, loadout = packed byte, pace }

local CarSim = require(script.Parent.CarSim)
local Collide = require(script.Parent.Collide)
local PartCatalog = require(script.Parent.PartCatalog)

local Stepper = {}

function Stepper.step(cars, onHit)
	for _, car in cars do
		CarSim.step(car.state, car.input, PartCatalog.stats(car.loadout), car.pace)
	end
	for i = 1, #cars - 1 do
		local a = cars[i]
		for j = i + 1, #cars do
			local b = cars[j]
			local closing, nx, nz =
				Collide.pair(a.state, b.state, PartCatalog.stats(a.loadout), PartCatalog.stats(b.loadout))
			if closing and onHit then
				onHit(a, b, closing, nx, nz)
			end
		end
	end
end

return Stepper
