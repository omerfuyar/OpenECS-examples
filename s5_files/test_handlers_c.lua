-- files.setHandlers, files.acceptDrops, files.setMenuEntry and files.setTemplates from C: shelf_c, the shelf plugin in C, passes the checks
-- of the plugin in Lua
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks_handlers.lua")

return {
  preset = "preset_handlers.lua",
  run = function(test)
    checks(test, "shelf_c")
    test.match(test.errors(), {}, "the errors")
  end,
}
