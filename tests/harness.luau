-- Loads the game's own ModuleScripts from disk with Roblox-style requires (script.Parent.X).
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local H = {}
local ROOT = "src"

function H.node(tree, name, parent, path)
	local self = { Name = name, Parent = parent, ClassName = "Folder", _path = path, _kids = {} }
	return setmetatable(self, {
		__index = function(t, k)
			if k == "WaitForChild" or k == "FindFirstChild" then
				return function(_, n)
					return t._kids[n]
				end
			end
			local kid = rawget(t, "_kids")[k]
			if not kid then
				error(`{name} has no child {tostring(k)}`)
			end
			return kid
		end,
	})
end

-- lune has no Random; this stand-in is seeded and good enough for building scenery
H.Random = {}
function H.Random.new(seed)
	local state = (seed or 1) * 7919 % 2147483647
	local r = {}
	function r:NextNumber(a, b)
		state = state * 48271 % 2147483647
		local v = state / 2147483647
		return a and a + (b - a) * v or v
	end
	function r:NextInteger(a, b)
		return math.floor(r:NextNumber(a, b + 0.999999))
	end
	return r
end

local function scan(path, name, parent)
	local dir = H.node(nil, name, parent, path)
	if fs.isFile(path .. "/init.luau") then
		dir.ClassName, dir._path = "ModuleScript", path .. "/init.luau"
	end
	for _, entry in fs.readDir(path) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			dir._kids[entry] = scan(full, entry, dir)
		elseif entry ~= "init.luau" then
			local base = entry:gsub("%.luau$", ""):gsub("%.server$", ""):gsub("%.client$", "")
			local n = H.node(nil, base, dir, full)
			n.ClassName = "ModuleScript"
			dir._kids[base] = n
		end
	end
	return dir
end

function H.fresh(extraEnv)
	local shared = scan(ROOT .. "/shared", "Shared")
	local server = scan(ROOT .. "/server", "Game")
	local client = scan(ROOT .. "/client", "Client")
	local rs = H.node(nil, "ReplicatedStorage")
	rs._kids.Shared = shared
	local cache = {}
	local env
	local function req(node)
		if cache[node] then
			return cache[node].v
		end
		local e = table.clone(env)
		e.script = node
		local fn = luau.load(fs.readFile(node._path), { debugName = node._path, environment = e, codegenEnabled = true })
		local v = fn()
		cache[node] = { v = v }
		return v
	end
	env = {
		require = req,
		game = {
			GetService = function(_, n)
				if n == "ReplicatedStorage" then
					return rs
				end
				error("service " .. n)
			end,
		},
		Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
		UDim2 = roblox.UDim2, UDim = roblox.UDim, Vector2 = roblox.Vector2, Instance = roblox.Instance,
		Region3 = roblox.Region3, ColorSequence = roblox.ColorSequence, NumberSequence = roblox.NumberSequence,
		NumberRange = roblox.NumberRange, Random = H.Random,
		typeof = typeof,
	}
	for k, v in extraEnv or {} do
		env[k] = v
	end
	return { shared = shared, server = server, client = client, require = req }
end

-- tiny test runner
local passed, failed = 0, 0
function H.test(name, fn)
	if H.only and not name:find(H.only, 1, true) then
		return
	end
	local ok, err = xpcall(fn, function(e)
		return debug.traceback(tostring(e), 2)
	end)
	if ok then
		passed += 1
		print("  ok    " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end
function H.eq(a, b, msg)
	if a ~= b then
		error(`{msg or "expected equal"}: got {tostring(a)}, wanted {tostring(b)}`, 2)
	end
end
function H.ok(v, msg)
	if not v then
		error(msg or "expected true", 2)
	end
end
function H.near(a, b, eps, msg)
	if math.abs(a - b) > eps then
		error(`{msg or "not close"}: got {a}, wanted {b}`, 2)
	end
end
function H.finish()
	print(`\n{passed} passed, {failed} failed`)
	return failed
end
return H
