-- the tool in Lua, with windows: its panel shows the words of the files, as checks.lua says
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  files = { "letter.txt", "gone.txt" },
  run = checks,
}
