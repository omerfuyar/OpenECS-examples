-- a session names its preset by its name when the name finds the file, however the preset was opened: the launcher opens a preset by its path, and
-- the session still finds it when OpenECS moves (OpenECS DESIGN 13.4)
return {
  preset = "user/presets/drawing.lua",
  presets = "user/presets",
  run = function(test)
    test.match(test.session().preset, "drawing", "the session names its preset by its name")
  end,
}
