-- a session that names its preset takes the menus, keys and settings from the preset again, and keeps the layout, the panels' state and the plugin's state
return {
  session = "saved/kept.lua",
  run = function(test)
    local menus = {}

    for _, item in ipairs(test.titleBar()) do
      if item.kind == "menu" then
        table.insert(menus, item.label)
      end
    end

    test.match(menus, { "File", "Panel", "Window" }, "the title bar's menus, which the preset leaves to the core")
    test.match(test.setting("ecs.reloadPlugins"), true, "the preset's setting")

    -- the layout, the lock and the dots are the user's, so they stay
    local session = test.session()
    test.match(session.workspaces[1].windows[1], {
      split = "vertical",
      { locked = true, panels = { { id = 1, state = { dots = { 10, 10 } } } } },
      { panels = { { id = 2, state = { dots = { 20, 20, 30, 30 } } }, { id = 3, state = { dots = {} } } } },
    }, "the session's layout")
    test.match(session.pluginState.marks.state, { placed = 7 }, "the plugin's state")

    -- the session's keys are gone with its settings: Ctrl+M no longer maximizes, and Ctrl+P no longer pops out
    test.key("Ctrl+M")
    test.key("Ctrl+P")
    session = test.session()
    test.match({ session.keys == nil, session.workspaces[1].keys == nil }, { true, true }, "the keys, which the preset does not give")
    test.match({ session.workspaces[1].windows[1][2].maximized == nil, #session.workspaces[1].windows }, { true, 1 }, "the layout after the keys")

    -- resetting the layout reads the session again, and its workspace takes its keys from the preset again
    test.call("ecs.layout.reset")
    test.key("Ctrl+M")
    session = test.session()
    test.match({ session.workspaces[1].keys == nil, session.workspaces[1].windows[1][2].maximized == nil }, { true, true }, "the keys after a reset")

    -- a saved session names its preset again, by the path it was found at
    test.match(session.preset:sub(-#"preset.lua"), "preset.lua", "the preset that the session names")
    test.match(session.settings["ecs.titleMenus"], nil, "the settings that the session saves")
  end,
}
