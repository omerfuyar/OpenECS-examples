-- the picture in C, on workspace 2, passes the checks of the picture in Lua: ui's macro describes the same canvas, and the plugin's own function draws it
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch2")
    test.wait(0.2)
    test.match(test.panel(2).test.room, test.panel(1).test.room, "the picture's place in C and in Lua")
    checks(test, 2)
  end,
}
