-- files.setHandlers and files.acceptDrops from Lua: the shelf plugin opens, chooses and renames the panel's files, adds a note to a delete's
-- question, and takes dropped text
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks_handlers.lua")

return {
  preset = "preset_handlers.lua",
  run = function(test)
    checks(test, "shelf")
    test.match(test.errors(), {}, "the errors")
  end,
}
