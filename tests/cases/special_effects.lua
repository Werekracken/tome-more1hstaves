-- What the arcing and crippling egos do in combat. Runs in both suites: on the addon's egos (unit), and on
-- the ToME egos they were copied from (integration). The second run is what shows that the stand-ins below
-- still match what ToME's own code uses.

local lu = require "vendor.luaunit"
local engine = require "support.engine"

--- newWorld: returns a world from support/worlds.lua. names: the arcing and crippling egos to test.
return function(newWorld, names)
	local tests = {}

	-- A fight on a line of tiles, with one actor on each. Returns the arcing effect's result: every
	-- projection as {kind, x, damage}.
	local function arc(others, percent)
		local world = newWorld()
		local target = {x = 1, y = 1, foe = true, reachable = true}
		local actors, hits = {target}, {}
		for _, a in ipairs(others) do
			actors[#actors+1] = a
			a.x, a.y = #actors, 1
		end
		local who = engine.strict("attacker", {
			combatSpellpower = function() return 50 end,
			combatStatScale = function(_, power) return power end,
			spellCrit = function(_, dam) return dam * 2 end,
			reactionToward = function(_, a) return a.foe and -100 or 100 end,
			canProject = function(_, _, x) return actors[x].reachable end,
			project = function(_, tg, x, _, damtype, dam)
				lu.assertEquals(damtype, "LIGHTNING")
				hits[#hits+1] = {tg.type, x, dam}
			end,
		})
		local stubs = {
			rng = engine.strict("rng", {
				percent = function() return percent end,
				table = function(t)
					lu.assertTrue(#t <= 1, "more than the one other enemy in reach could be struck")
					return t[1]
				end,
			}),
			core = {fov = {circle_grids = function()
				local grids = {}
				for x = 1, #actors + 1 do grids[x] = {[1] = true} end -- one tile is empty
				return grids
			end}},
			engine = {
				Map = engine.strict("Map", {ACTOR = 1}),
				DamageType = engine.strict("DamageType", {LIGHTNING = "LIGHTNING"}),
			},
			game = engine.strict("game", {
				level = {map = setmetatable({particleEmitter = function() end}, {
					__call = function(_, x) return actors[x] end,
				})},
				playSoundNear = function() end,
			}),
		}
		local special = world.ego(names.arcing).combat.special_on_hit
		world.with(stubs, function()
			lu.assertStrContains(special.desc({}, who, special), "50") -- the item's tooltip
			special.fct({}, who, target, 10, special)
		end)
		return hits
	end

	function tests.test_arcing_strikes_the_target_and_a_second_enemy_but_never_a_friend()
		lu.assertEquals(arc({
			{foe = true, reachable = true}, {foe = false, reachable = true}, {foe = true, reachable = false},
		}, true), {{"hit", 1, 100}, {"beam", 2, 100}})
	end

	function tests.test_arcing_strikes_a_lone_target_once_and_only_some_of_the_time()
		lu.assertEquals(arc({}, true), {{"beam", 1, 100}})
		lu.assertEquals(arc({}, false), {})
	end

	function tests.test_crippling_cripples_the_target()
		local effects = {}
		local who = engine.strict("attacker", {combatAttack = function() return 30 end})
		local target = engine.strict("target", {
			EFF_CRIPPLE = "EFF_CRIPPLE",
			setEffect = function(_, id, turns, params) effects[#effects+1] = {id, turns > 0, params.src == who, params.apply_power} end,
		})
		newWorld().ego(names.crippling).combat.special_on_crit.fct({}, who, target)
		lu.assertEquals(effects, {{"EFF_CRIPPLE", true, true, 30}})
	end

	return tests
end
