-- the picker in C: its menu's row More opens a submenu with ECSPopup_OpenFrom, which submenu.lua checks, and its finder opens below the
-- title bar's field with ECSPanel_FindTitleButton and takes typed text with ECSPopup_SetTextInput, which find.lua checks; its items of
-- the menus, added with ECSMenu_Add, menus.lua checks
local dir = debug.getinfo(1, "S").source:match("^@(.*[/\\])")
local submenu, find, menus = dofile(dir .. "submenu.lua"), dofile(dir .. "find.lua"), dofile(dir .. "menus.lua")

return {
  preset = "preset_c.lua",
  run = function(test)
    submenu(test)
    menus(test, "picker_c")
    find(test, "picker_c.find")
  end,
}
