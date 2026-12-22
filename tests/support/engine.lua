-- The few pieces of ToME that the addon's files need in order to load outside the game.
-- Keep it small: if a stub needs ToME's own rules to be useful, test against the real game code
-- instead (see worlds.lua).

local M = {}

-- ToME adds this to Lua's own strings. The real one also translates.
string.tformat = string.format -- luacheck: ignore 122 142 143

--- An environment for addon files. Using a global that is neither standard Lua nor in stubs is an
-- error, so a missing stub fails loudly instead of acting as nil.
function M.env(stubs)
	return setmetatable(stubs, {__index = function(_, name)
		local value = _G[name]
		if value == nil then error("the tests have no stub for the global '"..tostring(name).."'", 2) end
		return value
	end})
end

--- A table that acts as an object of the game: using a field it doesn't have is an error.
function M.strict(what, t)
	return setmetatable(t, {__index = function(_, name)
		error("the tests' "..what.." has no '"..tostring(name).."'", 2)
	end})
end

--- A stand-in for require that only knows the given modules.
function M.requirer(modules)
	return function(name)
		return modules[name] or error("module '"..name.."' not found (no stub)", 2)
	end
end

--- Read the addon's init.lua, and check that it turns on both folders the addon needs. ToME ignores a
-- folder that isn't turned on, without any error.
function M.init()
	local init = {}
	setfenv(assert(loadfile("init.lua")), init)()
	assert(init.hooks and init.data, "init.lua doesn't turn on both hooks and data, so the addon does nothing")
	return init
end

--- Where a path like /data-more1hstaves/staves.lua is in this repo. Nil for ToME's own files.
function M.addonFile(path, init)
	local file, count = path:gsub("^/data%-"..init.short_name.."/", "data/")
	return count == 1 and file or nil
end

return M
