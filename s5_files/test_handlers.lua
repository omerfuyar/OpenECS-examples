-- files.setHandlers, files.acceptDrops, files.setMenuEntry and files.setTemplates from Lua: the shelf plugin opens, chooses and renames the
-- panel's files, adds a note to a delete's question, takes dropped text, adds an entry to a file's menu and makes cards from templates
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks_handlers.lua")

return {
  preset = "preset_handlers.lua",
  run = function(test)
    checks(test, "shelf")
    test.match(test.errors(), {}, "the errors")
  end,
}
