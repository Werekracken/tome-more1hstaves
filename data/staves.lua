local Stats = require "engine.interface.ActorStats"
local DamageType = require "engine.DamageType"

-- Make a staff with one of these egos look one-handed, like the game's own
-- "short " staff ego does: the 1H sprite on the character and the 1H
-- inventory icon. It runs once all egos are applied.
-- Random artifacts can have several short egos, in any order. The game's own
-- add "_1h" without checking for it, so leave what they change to them, and
-- don't let the weight drop below that of a staff with one of these egos.
-- It must not use upvalues: the game saves item functions with string.dump,
-- which drops them.
local function finish_short_staff(e)
	local game_sprite, game_icon = false, false
	for _, ego in ipairs(e.ego_list or {}) do
		local name = ego[1].name
		if name == "short " then
			game_sprite, game_icon = true, true
		elseif name == "magewarrior's short " then
			game_sprite = true
		end
	end
	if not game_sprite and e.moddable_tile and e.moddable_tile:find("_hand_08_0[1-5]$") then
		e.moddable_tile = e.moddable_tile:gsub("_hand_08_0([1-5])$", "_hand_08_0%1_1h")
	end
	if not game_icon and e.image and e.image:find("staff_") and not e.image:find("_1h%.png$") then
		e.image = e.image:gsub("%.png$", "_1h.png")
	end
	if e.encumber and e.encumber < 3 then e.encumber = 3 end
end

newEntity{
	power_source = {technique=true},
	name = "cruel short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {cruel=true, short=true},
	level_range = {1, 50},
	encumber = -2,
	rarity = 3,
	cost = 4,
	combat = {
		accuracy_effect_scale = 0.5,
	},
	wielder = {
		combat_spellcrit = resolvers.mbonus_material(5, 5),
		combat_critical_power = resolvers.mbonus_material(5, 5),
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {arcane=true},
	name = "potent short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {potent=true, short=true},
	level_range = {1, 50},
	encumber = -2,
	rarity = 3,
	cost = 5,
	combat = {
		accuracy_effect_scale = 0.5,
		dam = resolvers.mbonus_material(5, 2),
	},
	wielder = {
		combat_spellpower = resolvers.mbonus_material(3, 2),
	},
	resolvers.command_staff(),
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {arcane=true},
	name = "surging short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {surging=true, short=true},
	level_range = {1, 50},
	encumber = -2,
	rarity = 5,
	cost = 10,
	combat = {
		accuracy_effect_scale = 0.5,
	},
	wielder = {
		spellsurge_on_crit = resolvers.mbonus_material(5, 2),
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {nature=true},
	name = "lifebinding short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {lifebinding=true, short=true},
	level_range = {20, 50},
	greater_ego = 1,
	encumber = -2,
	rarity = 16,
	cost = 35,
	combat = {
		accuracy_effect_scale = 0.5,
	},
	wielder = {
		combat_spellpower = resolvers.mbonus_material(7, 3),
		life_regen = resolvers.mbonus_material(10, 5, function(e, v) v=v/10 return 0, v end),
		healing_factor = resolvers.mbonus_material(10, 10, function(e, v) v=v/100 return 0, v end),
		inc_stats = {
			[Stats.STAT_CON] = resolvers.mbonus_material(4, 3),
		},
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {arcane=true},
	name = "infernal short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {infernal=true, short=true},
	level_range = {20, 50},
	greater_ego = 1,
	encumber = -2,
	rarity = 16,
	cost = 35,
	combat = {
		accuracy_effect_scale = 0.5,
	},
	wielder = {
		combat_spellpower = resolvers.mbonus_material(7, 3),
		combat_critical_power = resolvers.mbonus_material(15, 15),
		see_invisible = resolvers.mbonus_material(15, 5),
		melee_project = {
			[DamageType.FIRE] = resolvers.mbonus_material(10, 15),
		},
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {arcane=true},
	name = "arcing short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {arcing=true, short=true},
	level_range = {1, 50},
	unique_ego = 1,
	encumber = -2,
	rarity = 5,
	cost = 10,
	combat = {
		accuracy_effect_scale = 0.5,
		special_on_hit = {
			desc=function(self, who, special)
				local dam = special.arc(who)
				return ("#LIGHT_GREEN#25%%#LAST# chance for lightning to strike from the target to a second target dealing #VIOLET#%d#LAST# damage"):tformat(dam)
			end,
			arc=function(who)
				local dam = math.max(15, math.floor(who:combatStatScale(who:combatSpellpower(), 1, 150)))
				return dam
			end,
			on_kill=1,
			fct=function(combat, who, target, dam, special)
				if not rng.percent(25) then return end
				local tgts = {}
				local x, y = target.x, target.y
				local grids = core.fov.circle_grids(x, y, 10, true)
				local tg = {type="beam", range=10, friendlyfire=false, x=target.x, y=target.y}
				for gx, ys in pairs(grids) do for gy in pairs(ys) do
					local a = game.level.map(gx, gy, engine.Map.ACTOR)
					if a and a ~= target and who:reactionToward(a) < 0 and who:canProject(tg, gx, gy) then
						tgts[#tgts+1] = a
					end
				end end

				-- Pick a random second target, or strike the first target again
				local target2 = rng.table(tgts) or target
				local arc_dam = who:spellCrit(special.arc(who))

				if target2 ~= target then who:project({type="hit"}, target.x, target.y, engine.DamageType.LIGHTNING, arc_dam) end
				who:project(tg, target2.x, target2.y, engine.DamageType.LIGHTNING, arc_dam)
				game.level.map:particleEmitter(x, y, math.max(math.abs(target2.x-x), math.abs(target2.y-y)), "lightning", {tx=target2.x-x, ty=target2.y-y})
				game:playSoundNear(who, "talents/lightning")
			end
		},
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {technique=true},
	name = "crippling short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {crippling=true, short=true},
	level_range = {1, 50},
	rarity = 15,
	greater_ego = 1,
	unique_ego = 1,
	encumber = -2,
	cost = 40,
	wielder = {
		combat_physcrit = resolvers.mbonus_material(5, 3),
	},
	combat = {
		accuracy_effect_scale = 0.5,
		special_on_crit = {desc=_t"Cripple the target reducing mind, spell, and combat action speeds by 30%", fct=function(combat, who, target)
			target:setEffect(target.EFF_CRIPPLE, 4, {src=who, apply_power=who:combatAttack(combat)})
		end},
	},
	resolvers.genericlast(finish_short_staff),
}

newEntity{
	power_source = {technique=true},
	name = "crushing short ", prefix=true, instant_resolve=true, dual_wieldable = true,
	slot_forbid = false,
	twohanded = false,
	keywords = {crushing=true, short=true},
	level_range = {20, 50},
	greater_ego = 1,
	encumber = -2,
	rarity = 20,
	cost = 40,
	combat = {
		accuracy_effect_scale = 0.5,
	},
	wielder = {
		combat_atk = resolvers.mbonus_material(10, 3),
		combat_apr = resolvers.mbonus_material(5, 3),
		resists_pen = {
			['all'] = resolvers.mbonus_material(5, 3),
		},
	},
	resolvers.genericlast(finish_short_staff),
}
