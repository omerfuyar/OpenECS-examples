-- a tool that starts from a session shows its preset's icon: the icon's path is relative to the preset that the session names, not to the
-- session's folder or the launcher's preset
return {
  session = "saved/icon.lua",
  run = function(test)
    test.match({ test.icon() }, { 32, 32 }, "the main window's icon")
  end,
}
