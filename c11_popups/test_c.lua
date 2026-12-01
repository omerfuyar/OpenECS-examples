-- the picker in C: its menu's row More opens a submenu with ECSPopup_OpenFrom, which submenu.lua checks
local submenu = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "submenu.lua")

return {
  preset = "preset_c.lua",
  run = submenu,
}
