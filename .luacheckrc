-- ToME runs addons on LuaJIT (Lua 5.1).
std = "luajit"
codes = true
max_line_length = false

exclude_files = {
  ".luarocks",
  ".install",
  "tests/vendor",
}

-- Hook and item callbacks get arguments fixed by the game (self, data, who,
-- combat, ...) that are often unused.
unused_args = false

-- Extensions provided by the T-Engine4 environment.
read_globals = {
  table = { fields = { "clone" } },
}

-- init.lua declares the addon by setting these globals; any other global there
-- (for example a typo such as `hook = true`) is reported.
files["init.lua"] = {
  globals = {
    "long_name", "short_name", "for_module", "version", "addon_version",
    "weight", "author", "tags", "homepage", "description",
    "overload", "superload", "hooks", "data",
  },
}

-- Data files run in the game's entity loader environment.
files["data/"] = {
  read_globals = {
    "newEntity", "loading_list", "resolvers",
    "_t", "rng", "core", "engine", "game",
  },
}
