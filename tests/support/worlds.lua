-- ToME's staff egos and stores with the addon loaded, in two versions:
--   simple()         a short imitation of how ToME loads files and makes a staff, for the unit tests
--   real(gamecode)   ToME's own engine, staves, egos and stores, for the integration tests
-- Both run the same tests (cases/short_staves.lua), so the imitation can't drift from the game without
-- a test failing.
--
-- A world has:
--   egos, stores      ToME's lists with the addon's changes
--   vanilla           the same two lists without the addon
--   other_egos        another of ToME's ego lists, which the addon should leave alone
--   ego(name)         one ego from those lists
--   staff(tier, ...)  a finished staff of a tier from 1 to 5, with the named egos
--   with(stubs, f)    runs f while the egos' functions get their globals, such as game, from stubs

local engine = require "support.engine"

local M = {}

local EGO_FILE = "/data/general/objects/egos/staves.lua"
local OTHER_EGO_FILE = "/data/general/objects/egos/weapon.lua"
local STORE_FILE = "/data/general/stores/basic.lua"

local function noop() end

-- load(file, no_default) returns the entities in one of ToME's files, and bindAddon() runs the addon's
-- hooks/load.lua. globals is the table that ToME's and the addon's functions get their globals from.
local function newWorld(globals, load, bindAddon)
	local world = {vanilla = {egos = load(EGO_FILE, true), stores = load(STORE_FILE)}}
	bindAddon()
	world.egos, world.stores = load(EGO_FILE, true), load(STORE_FILE)
	world.other_egos = load(OTHER_EGO_FILE, true)

	function world.ego(name)
		for _, list in ipairs{world.egos, world.other_egos} do
			for _, e in ipairs(list) do if e.name == name then return e end end
		end
		error("no ego '"..name.."'")
	end

	function world.with(stubs, f)
		local before = {}
		for name, stub in pairs(stubs) do before[name], globals[name] = rawget(globals, name), stub end
		local ok, err = pcall(f)
		for name in pairs(stubs) do globals[name] = before[name] end
		if not ok then error(err, 0) end
	end

	return world
end

function M.simple()
	local function copy(t)
		if type(t) ~= "table" then return t end
		local new = {}
		for k, v in pairs(t) do new[k] = copy(v) end
		return new
	end

	-- Resolvers: mbonus_material always gives its highest bonus, and the others run last.
	local last = {genericlast = function(e, f) f(e) end, command_staff = function(e) assert(e.combat.dam) end}
	local resolvers = {mbonus_material = function(max, add, f)
		add = add or 0
		if f then return select(2, f({}, max + add)) end
		return max + add
	end}
	for name in pairs(last) do resolvers[name] = function(f) return {__resolver = name, f} end end

	local short = {name = "short ", prefix = true, rarity = 15, level_range = {1, 50}, keywords = {short = true},
		slot_forbid = false, twohanded = false, dual_wieldable = true, combat = {accuracy_effect_scale = 0.5},
		resolvers.genericlast(function(e)
			e.image = e.image:gsub("%.png", "_1h.png")
			e.moddable_tile = e.moddable_tile.."_1h"
		end),
	}
	local magewarrior = copy(short) -- unlike "short ", it doesn't change the image
	magewarrior.name, magewarrior.keywords = "magewarrior's short ", {magewarrior = true}
	magewarrior[1] = resolvers.genericlast(function(e) e.moddable_tile = e.moddable_tile.."_1h" end)
	local staff_filter = {type = "weapon", subtype = "staff", id = true, tome_drops = "store"}
	local files = {
		[EGO_FILE] = {{name = "cruel ", prefix = true, rarity = 3, level_range = {1, 50}, keywords = {cruel = true}}, short, magewarrior},
		[OTHER_EGO_FILE] = {{name = "arcing ", prefix = true}},
		[STORE_FILE] = {
			{define_as = "STAFF_WEAPON", store = {nb_fill = 4, filters = function() return copy(staff_filter) end}},
			{define_as = "GATES_STAFF_WEAPON", store = {nb_fill = 2, filters = {staff_filter, {type = "charm"}}}},
			{define_as = "POTION", store = {nb_fill = 3, filters = {{type = "scroll"}}}},
		},
	}

	local init = engine.init()
	local globals = engine.env{
		_t = function(s) return s end, resolvers = resolvers,
		require = engine.requirer{
			["engine.interface.ActorStats"] = engine.strict("ActorStats", {STAT_CON = 6}),
			["engine.DamageType"] = engine.strict("DamageType", {FIRE = "FIRE"}),
		},
	}
	globals.table = setmetatable({clone = copy}, {__index = table})

	local hooks = {}
	local Entity = {}
	function Entity:loadList(file, no_default, res, mod, loaded)
		res, loaded = res or {}, loaded or {}
		local function add(e)
			res[#res+1] = e
			if e.define_as then res[e.define_as] = e end
		end
		local addon_file = engine.addonFile(file, init)
		if addon_file then
			setfenv(assert(loadfile(addon_file)), setmetatable({newEntity = add, loading_list = res}, {
				__index = globals, __newindex = globals,
			}))()
		else
			for _, e in ipairs(assert(files[file], "no file "..file)) do add(copy(e)) end
		end
		for _, hook in ipairs(hooks) do
			hook(self, {file = file, no_default = no_default, res = res, mod = mod, loaded = loaded})
		end
		return res
	end

	local world = newWorld(globals, function(file, no_default) return Entity:loadList(file, no_default) end, function()
		local class = {bindHook = function(_, name, f)
			assert(name == "Entity:loadList", "the tests don't imitate the hook "..name)
			hooks[#hooks+1] = f
		end}
		setfenv(assert(loadfile("hooks/load.lua")), engine.env{require = engine.requirer{["engine.class"] = class}})()
	end)

	-- Like ToME, an ego's numbers are added to the staff's, and its other values replace them.
	local function merge(e, ego)
		for k, v in pairs(ego) do
			if type(k) == "number" then e[#e+1] = v
			elseif type(v) == "table" then e[k] = e[k] or {} merge(e[k], v)
			elseif type(v) == "number" then e[k] = (e[k] or 0) + v
			else e[k] = v end
		end
	end
	function world.staff(tier, ...)
		local e = {
			name = "staff", type = "weapon", subtype = "staff", slot = "MAINHAND", slot_forbid = "OFFHAND",
			twohanded = true, encumber = 5, combat = {dam = 5 + 5 * tier}, wielder = {combat_spellpower = 3 * tier},
			image = "object/staff_"..tier..".png", moddable_tile = "%s_hand_08_0"..tier,
		}
		for _, name in ipairs{...} do
			local ego = copy(world.ego(name))
			assert(ego.prefix and ego.rarity and ego.level_range, "ToME can't pick the ego '"..name.."'")
			ego.name, ego.rarity, ego.level_range = nil, nil, nil
			merge(e, ego)
			e.name = name..e.name
			e.ego_list = e.ego_list or {}
			table.insert(e.ego_list, {world.ego(name)})
		end
		for i, r in ipairs(e) do last[r.__resolver](e, r[1]) e[i] = nil end
		return e
	end
	return world
end

-- Stands in for the parts of ToME written in C, such as drawing. The files loaded below only touch these
-- while they load, so they're taken away again afterwards.
local function anything()
	local any = {}
	local function same() return any end
	local meta = {__index = setmetatable({}, {__index = same}), __call = same}
	for _, op in ipairs{"add", "sub", "mul", "div", "pow", "unm"} do meta["__"..op] = same end
	return setmetatable(any, meta)
end

local function loadRealWorld(gamecode)
	local init = engine.init()
	local any, exit = anything(), os.exit

	-- Find files where ToME would: the addon's in this repo, the rest in the installed game.
	local lua_loadfile = loadfile
	local function readFile(path)
		if path:find("^/engine/") then return gamecode.engine(path:sub(2)) end
		return gamecode.tome(path:sub(2))
	end
	function _G.loadfile(path)
		if not path:find("^/") then return lua_loadfile(path) end
		local addon_file = engine.addonFile(path, init)
		if addon_file then return lua_loadfile(addon_file) end
		return loadstring("local function print() end "..readFile(path), "@"..path) -- ToME logs all it does
	end
	table.insert(package.loaders, 2, function(name)
		if not name:find("^engine%.") and not name:find("^mod%.") then return end
		return assert(loadfile("/"..name:gsub("%.", "/")..".lua"))
	end)

	-- Rolls: always the highest number and the first entry, and only sure things happen.
	_G.rng = {
		range = function(_, max) return max end,
		mbonus = function(max) return max end,
		percent = function(chance) return chance >= 100 end,
		table = function(t) return t[1] end,
		tableIndex = function(t, ignore)
			local keys = {}
			for k in pairs(t) do if not ignore[k] then keys[#keys+1] = k end end
			table.sort(keys)
			return keys[1]
		end,
	}
	_G._t, _G._getFlagI18N = function(s) return s end, noop -- translations
	_G.__uids = {}
	_G.config = {settings = {cheat = true}} -- makes ToME check that items can be saved
	_G.game = {uniques = {}, addEntity = noop}
	_G.core, _G.fs = any, {}
	package.loaded.lpeg = any
	-- Parts of the engine that only matter in a running game.
	for _, name in ipairs{
		"engine.Astar", "engine.Chat", "engine.GetQuantity", "engine.Map", "engine.Particles", "engine.Savefile",
		"engine.Shader", "engine.Target", "engine.dialogs.GetQuantity", "engine.ui.Dialog", "mod.dialogs.ShowStore",
	} do package.loaded[name] = {} end

	require "engine.utils"
	rawset(os, "exit", exit) -- utils replaces it
	_G.fs = {exists = function() return true end}
	require "engine.class"
	require "engine.colors"
	require "engine.resolvers"
	require "engine.Entity"
	local DamageType = require "engine.DamageType"
	DamageType:loadDefinition("/data/damage_types.lua")
	local Stats = require "engine.interface.ActorStats"
	for args in gamecode.tome("mod/load.lua"):gmatch("\nActorStats:defineStat(%b())") do
		assert(loadstring("local stats = ... stats:defineStat"..args))(Stats)
	end
	-- Loading every talent would take much of the game, and the staves only use their ids.
	local Talents = require "engine.interface.ActorTalents"
	local talents_class = getmetatable(Talents).__index
	setmetatable(Talents, {__index = function(_, name)
		return type(name) == "string" and name:find("^T_") and name or talents_class[name]
	end})
	require "mod.resolvers"
	local Object = require "mod.class.Object"
	local Store = require "mod.class.Store"
	local Zone = require "mod.class.Zone"
	_G.core = nil

	local world = newWorld(_G, function(file, no_default)
		return (file == STORE_FILE and Store or Object):loadList(file, no_default)
	end, assert(loadfile("hooks/load.lua")))

	local lists = {}
	local level = {
		level = 50,
		getEntitiesList = function(_, name) return lists[name] end,
		setEntitiesList = function(_, name, list) lists[name] = list end,
	}
	local zone = setmetatable({
		base_level = 1, specific_base_level = {}, object_list = Object:loadList("/data/general/objects/staves.lua"),
	}, {__index = Zone})

	-- ToME picks and applies a single ego, as it does for loot and shops. Several are added to a finished
	-- staff together, as ToME does for random artifacts.
	function world.staff(tier, ...)
		local names = {...}
		local one = #names == 1 and names[1]
		local o = assert(zone:makeEntity(level, "object", {
			special = function(e) return e.material_level == tier end,
			ego_filter = {tries = {one and {name = one} or nil}},
		}, nil, true), "ToME has no staff of tier "..tier)
		if one then
			assert(o.egoed, "ToME can't pick the ego '"..one.."'")
			return o
		end
		for _, name in ipairs(names) do zone:applyEgo(o, world.ego(name), "object") end
		o:resolve()
		o:resolve(nil, true)
		return o
	end

	return world
end

--- gamecode is support/gamecode.lua. ToME's files replace some of Lua's own globals, so there is only
-- one of these worlds, and no other tests should run in the same process.
local loaded, real_world
function M.real(gamecode)
	if loaded == nil then loaded, real_world = pcall(loadRealWorld, gamecode) end
	if not loaded then error(real_world, 0) end
	return real_world
end

return M
