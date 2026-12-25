-- the to-do list in C, called from C as checks.lua says
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset_c.lua",
  run = function(test)
    checks(test, "tasks_c", "remote_c")
  end,
}
