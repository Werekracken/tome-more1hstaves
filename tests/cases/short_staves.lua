-- What the addon adds, and what it should leave alone. Runs in both suites: on an imitation of how ToME
-- makes staves (unit) and on ToME's own code and data (integration). See support/worlds.lua.

local lu = require "vendor.luaunit"

-- Every function in t and the tables in it, by its path. Skips links to other whole objects.
local function functionsIn(t, path, found)
	path, found = path or "", found or {}
	for k, v in pairs(t) do
		local where = path.."/"..tostring(k)
		if type(v) == "function" then found[where] = v
		elseif type(v) == "table" and not rawget(v, "__CLASSNAME") then functionsIn(v, where, found) end
	end
	return found
end

local function assertResolved(t, where)
	for k, v in pairs(t) do
		if type(v) == "table" and k ~= "ego_list" and k ~= "self" and not rawget(v, "__CLASSNAME") then
			lu.assertNil(v.__resolver, where..": "..tostring(k).." isn't resolved")
			assertResolved(v, where)
		end
	end
end

local function names(list)
	local found = {}
	for i, e in ipairs(list) do found[i] = e.name end
	return found
end

--- newWorld: returns a world from support/worlds.lua.
return function(newWorld)
	local tests = {}

	-- The addon's egos: whatever follows ToME's own in the list.
	local function addedEgos(world)
		local added = {}
		for i = #world.vanilla.egos + 1, #world.egos do added[#added+1] = world.egos[i] end
		lu.assertTrue(#added > 0, "the addon added no egos")
		return added
	end

	function tests.test_every_ego_makes_a_staff_of_any_tier_one_handed_like_the_games_own_short_staves()
		local world = newWorld()
		for tier = 1, 5 do
			local plain, short = world.staff(tier), world.staff(tier, "short ")
			for _, ego in ipairs(addedEgos(world)) do
				local staff = world.staff(tier, ego.name)
				local where = staff.name.." (tier "..tier..")"
				for _, field in ipairs{"type", "subtype", "slot", "slot_forbid", "twohanded", "dual_wieldable", "image", "moddable_tile"} do
					lu.assertEquals(staff[field], short[field], where..": "..field)
				end
				lu.assertEquals(staff.combat.accuracy_effect_scale, short.combat.accuracy_effect_scale, where)
				lu.assertTrue(staff.encumber > 0 and staff.encumber < plain.encumber, where..": weight")
				lu.assertTrue(staff.combat.dam >= plain.combat.dam, where..": damage")
				assertResolved(staff, where)
			end
		end
	end

	function tests.test_a_short_name_shows_which_ego_a_staff_has()
		for _, ego in ipairs(addedEgos(newWorld())) do
			local kind = ego.name:match("^(%w+) short $")
			lu.assertNotNil(kind, "'"..ego.name.."' isn't named like the others")
			lu.assertEquals(ego.keywords, {[kind] = true, short = true}, ego.name)
		end
	end

	-- Random artifacts can have several of the addon's and ToME's short egos. There's no image ending in _1h_1h.
	function tests.test_a_staff_with_several_short_egos_looks_and_weighs_the_same_as_with_one()
		local world = newWorld()
		local short, egos = world.staff(1, "short "), addedEgos(world)
		local combinations = {{egos[1].name, egos[2].name, egos[3].name}}
		for _, ego in ipairs(egos) do
			for _, other in ipairs{"short ", "magewarrior's short "} do
				combinations[#combinations+1] = {ego.name, other}
				combinations[#combinations+1] = {other, ego.name}
			end
		end
		for _, names_used in ipairs(combinations) do
			local staff = world.staff(1, unpack(names_used))
			local where = table.concat(names_used, "+")
			lu.assertEquals(staff.image, short.image, where)
			lu.assertEquals(staff.moddable_tile, short.moddable_tile, where)
			lu.assertEquals(staff.encumber, world.staff(1, egos[1].name).encumber, where)
		end
	end

	-- ToME saves an item's functions without their upvalues, so using one is an error after loading a game.
	function tests.test_items_with_the_egos_can_be_saved_and_loaded()
		for _, ego in ipairs(addedEgos(newWorld())) do
			for where, f in pairs(functionsIn(ego)) do
				lu.assertNil(debug.getupvalue(f, 1), ego.name..where.." uses an upvalue")
			end
		end
	end

	function tests.test_the_games_own_egos_and_staves_are_left_alone()
		local world = newWorld()
		local before, after = names(world.vanilla.egos), names(world.egos)
		for i, name in ipairs(before) do lu.assertEquals(after[i], name) end
		for _, name in ipairs(names(world.other_egos)) do lu.assertNotStrContains(name, "short") end

		world.staff(1, addedEgos(world)[1].name)
		for _, staff in ipairs{world.staff(1), world.staff(1, "cruel ")} do
			lu.assertTrue(staff.twohanded, staff.name)
			lu.assertEquals(staff.slot_forbid, "OFFHAND", staff.name)
			lu.assertNotStrContains(staff.image, "_1h", staff.name)
		end
	end

	function tests.test_staff_stores_stock_more_staves_and_everything_they_did_before()
		local world = newWorld()
		-- A store picks one filter for each item: from a list, or whatever a function returns.
		local function filters(def)
			return type(def.store.filters) == "function" and {def.store.filters()} or def.store.filters
		end
		for _, name in ipairs{"STAFF_WEAPON", "GATES_STAFF_WEAPON"} do
			local before, after = world.vanilla.stores[name], world.stores[name]
			lu.assertNotNil(before, "ToME no longer has the store "..name)
			lu.assertTrue(after.store.nb_fill > before.store.nb_fill, name)
			local old, new = filters(before), filters(after)
			lu.assertEquals(#new, #old + 1, name)
			for i, filter in ipairs(old) do lu.assertEquals(new[i], filter, name) end
			lu.assertEquals(new[#new], old[1], name..": not the kind of staff it already stocks")
		end
		lu.assertEquals(world.stores.POTION.store.nb_fill, world.vanilla.stores.POTION.store.nb_fill)
		lu.assertEquals(#world.stores, #world.vanilla.stores)
	end

	return tests
end
