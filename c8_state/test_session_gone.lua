-- a session whose preset is gone opens as it was saved, with its own menus, keys and settings
return {
  session = "saved/gone.lua",
  run = function(test)
    local menus = {}

    for _, item in ipairs(test.titleBar()) do
      if item.kind == "menu" then
        table.insert(menus, item.label)
      end
    end

    test.match(menus, { "Window" }, "the session's menus")
    test.match(test.setting("ecs.reloadPlugins"), false, "the session's setting")

    test.key("Ctrl+M")
    test.match(test.session().workspaces[1].windows[1][2].maximized, true, "the group that the session's workspace key maximized")
    test.match(test.session().preset, "../missing.lua", "the preset that the session still names")
  end,
}
