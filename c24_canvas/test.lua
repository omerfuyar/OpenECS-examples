-- the picture in Lua, on workspace 1, as the checks that the C plugin passes too say
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, 1)
  end,
}
