-- More 1H Staves
-- Adds this addon's staff egos and staff store changes right after the game
-- loads its own files, so game updates to those files are kept.

local class = require "engine.class"

local EXTRA = {
	["/data/general/objects/egos/staves.lua"] = "/data-more1hstaves/staves.lua",
	["/data/general/stores/basic.lua"] = "/data-more1hstaves/stores.lua",
}

class:bindHook("Entity:loadList", function(self, data)
	local extra = EXTRA[data.file]
	if extra then
		self:loadList(extra, data.no_default, data.res, data.mod, data.loaded)
	end
end)
