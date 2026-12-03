-- the board in Lua and in C with the setting ui.gpu off: both panels draw into pixels, and pass the checks they pass on the GPU, which read the
-- same colours, such as the show's picture's
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset_pixels.lua",
  run = function(test)
    checks(test, 1)
    test.call("ecs.workspace.switch2")
    test.wait(0.2)
    checks(test, 2)
  end,
}
