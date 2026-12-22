-- Runs one suite of tests: luajit tests/run.lua unit|integration [LuaUnit options]
-- One at a time, because the integration suite loads ToME's engine over Lua's own globals.
-- Run it from the repo root. See TESTING.md.

package.path = "./tests/?.lua;"..package.path
local lu = require "vendor.luaunit"
local gamecode = require "support.gamecode"
local worlds = require "support.worlds"

local short_staves = require "cases.short_staves"
local special_effects = require "cases.special_effects"

local function realWorld()
	gamecode.need()
	return worlds.real(gamecode)
end

local suites = {
	unit = {
		short_staves = short_staves(worlds.simple),
		special_effects = special_effects(worlds.simple, {arcing = "arcing short ", crippling = "crippling short "}),
	},
	integration = {
		short_staves = short_staves(realWorld),
		-- The addon's effects are copies of these ToME egos', so what these need from the game, those do too.
		special_effects = special_effects(realWorld, {arcing = "arcing ", crippling = " of crippling"}),
	},
}

local suite = table.remove(arg, 1) -- LuaUnit reads its own options from what's left
if not suites[suite] then
	io.stderr:write("Usage: luajit tests/run.lua unit|integration [LuaUnit options]\n")
	os.exit(2)
end
for name, tests in pairs(suites[suite]) do
	_G["Test_"..suite.."_"..name] = tests -- LuaUnit finds tests as globals named Test...
end

os.exit(lu.LuaUnit.run())
