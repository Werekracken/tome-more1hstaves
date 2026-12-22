# Testing

How this addon is tested and why. The approach comes from the [Gnomes addon](https://github.com/Werekracken/tome-gnomes/blob/main/TESTING.md), which also explains how to use it in other Tales of Maj'Eyal (ToME) addons.

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date. Cover what the addon is for first, then what could spoil a game, such as errors or items that break after loading a save. Skip rare cases with little effect, and anything another test already covers.

- **Test behavior:** each of the addon's egos makes a staff one-handed, like ToME's own short staves, and other staves stay two-handed.
- **Don't test data:** repeating an ego's bonuses, rarity or cost in a test only means editing them twice.
- **Leave to playtesting:** balance, how often short staves turn up, and how they look on a character.

## Running the checks

Run them before committing **and after every ToME update**.

| Check | What it catches | Windows | Linux | CI (Linux) |
|---|---|---|---|---|
| Luacheck | Typos in names, unused code | Yes | Yes | Yes |
| Unit tests | Bugs in the addon's own logic | Yes | Yes | Yes |
| Integration tests | ToME changing something the addon relies on | Yes, needs ToME | No | No |

### Windows

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs everything:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. If ToME isn't found, they fail. They don't need any DLC. Without the game, add `-SkipIntegration` to run everything else.

### Linux

Install LuaJIT and Luacheck, for example from your distribution's packages or LuaRocks. Then, from the repo's root folder:

```bash
luacheck .
luajit tests/run.lua unit
```

The integration tests are Windows only: `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`.

## Approach

**Load the real addon files.** Both suites read `init.lua`, run `hooks/load.lua`, and let its hook load the files in `data`, as the game does. The addon's code isn't rearranged to suit the tests. In the unit tests, using a global with no stub is an error, not a silent `nil`.

**Run the same tests twice.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So the tests in `tests/cases/short_staves.lua` are written once and run on two worlds from `tests/support/worlds.lua`:

- `simple` (unit): a short imitation of how ToME loads files, applies egos and defines stores.
- `real` (integration): ToME's own engine and item code, with its real staves, egos and staff stores. Dice rolls are fixed, and parts that only matter in a running game, such as drawing and the map, are stubbed.

If the imitation goes stale, the two disagree.

**Compare with the originals.** The arcing and crippling egos copy the effects of ToME's own. `tests/cases/special_effects.lua` runs on the addon's egos (unit) and on the ToME egos they came from (integration), with the same stand-ins for the fighters and the map. If ToME's versions start using something the stand-ins don't have, the integration tests fail, and the addon's copies probably need the same change.

**Read the game's files, don't start the game.** ToME's archives (`.team`, `.teae`) are zip files. `tests/support/gamecode.lua` reads single files from them with Windows' own `tar`. No game code is copied into this repo.

**Fail quickly, and say what broke.** LuaUnit's own text checks, such as `assertStrContains`, put the whole text in the message, and can take minutes to report a failure in a large ToME file. Checks on ToME's text use `gamecode.assertHas` instead. No test needs one yet. LuaUnit's checks are fine for short texts, such as an item's name.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| LuaUnit, not busted | LuaUnit is one Lua file, kept in `tests/vendor`. busted needs LuaRocks and compiled modules, which is awkward on Windows. |
| `tests/run.lua` runs one suite at a time | The integration tests load ToME's engine, which replaces some of Lua's own functions. The unit tests shouldn't run on those. |
| Integration tests don't run on CI | They need ToME, which can't be put on a public server. |
| Integration tests fail, not skip, when ToME isn't found | A check that quietly didn't run looks the same as one that passed. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. ToME loads only `init.lua`, `hooks` and `data`, so copy just those. |

## Adding a test

A new ego needs no new test: the tests in `short_staves.lua` cover every ego the addon adds.

1. Add other tests to `tests/cases/short_staves.lua`, or to `special_effects.lua` for what an ego does in combat. Either way they run in both suites. Put a new test file in `tests/cases`, say at the top which suites it runs in, and add it to them in `tests/run.lua`.
2. If it needs a new stub, keep it to a few lines, and let the `real` world use ToME's own code for it. To check what one of ToME's files contains, use `gamecode.assertHas`.
3. **Break the addon on purpose and check that the test fails.** For a bug fix, check that it fails without the fix.

If an integration test fails after a ToME update and the unit tests pass, ToME's code no longer behaves like the imitation, or now uses something the tests don't stub. The message names the ego, store or ToME file involved. Fix the addon and the tests' stand-ins together, then playtest that feature.
