-- the title bar's menu Panel lists every panel type, in a submenu for each plugin of several, by mouse and by keys

-- the types of the panels of the main window
local function types(test)
  local found = {}

  for _, panel in ipairs(test.panels()) do
    found[#found + 1] = panel.type
  end

  return found
end

-- the labels of the open menu's entries
local function labels(test)
  local found = {}

  for _, entry in ipairs(test.menu()) do
    if entry.label ~= "" then
      found[entry.label] = entry.keys or true
    end
  end

  return found
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(types(test), { "shapes.square" }, "the square alone")

    -- the core's settings file gives the menus File, Panel and Window. A click on Panel opens it: the tool's own panel types (from
    -- pluginsDir) at the top by title, then other plugins' types (a submenu for each plugin of several, and a lone type at the top
    -- level), each open type in the current workspace marked with a bullet
    local panel
    for _, part in ipairs(test.titleBar()) do
      panel = part.label == "Panel" and part.rect or panel
    end
    test.click(panel.x + panel.width / 2, panel.y + panel.height / 2)
    test.match(
      labels(test),
      { Frame = true, Square = "\u{2022}", Settings = true, panels = true, Launcher = true },
      "the tool's panels at the top and the others in the menu Panel"
    )

    -- typing searches the submenus: Settings opens the settings window, as no panel of its type is open
    test.text("Settings")
    test.choose("Settings")
    test.match(types(test), { "shapes.square", "settings.window" }, "the settings window opened from the menu Panel")

    -- a type whose panel is open gets the focus, and no second panel opens; its entry is marked
    test.call("ecs.app.menu")
    test.key("Right")
    test.match(labels(test), { Frame = true, Square = "\u{2022}", Settings = "\u{2022}", panels = true, Launcher = true }, "the open panels are marked")
    test.text("Square")
    test.choose("Square")
    test.match(types(test), { "shapes.square", "settings.window" }, "the square's panel is focused, not opened again")

    -- closing a panel and choosing it from Panel opens it again in the current workspace
    test.call("ecs.layout.close")
    test.match(types(test), { "settings.window" }, "the square closed")
    test.call("ecs.app.menu")
    test.key("Right")
    test.choose("Square")
    test.match(types(test), { "settings.window", "shapes.square" }, "reopened from the menu Panel")

    -- in another workspace, openOrFocus and the menu Panel open a new panel there rather than jumping back to workspace 1
    test.call("ecs.workspace.switch2")
    test.match(test.session().currentWorkspace, 2, "in workspace 2")
    test.call("ecs.app.menu")
    test.key("Right")
    test.match(labels(test), { Frame = true, Square = true, Settings = true, panels = true, Launcher = true }, "workspace 2 shows no open marks")
    test.choose("Square")
    test.match(test.session().currentWorkspace, 2, "stayed in workspace 2")
    test.match(types(test), { "settings.window", "shapes.square", "shapes.square" }, "opened a square in workspace 2")
    test.call("ecs.workspace.switch1")

    -- the panel list names panels.open as its type's open function, which the menu runs: it opens the list
    test.call("ecs.app.menu")
    test.key("Right")
    test.text("Panels")
    test.choose("Panels")
    test.match(types(test), { "settings.window", "shapes.square", "panels.list", "shapes.square" }, "the panel list opened from the menu Panel")

    -- the key after the prefix that opens the menus types nothing into their search: a key's text comes between its press and its release
    -- (OpenECS DESIGN 4.6). Then typing searches the open menu, Panel here, whose entries hold the text anywhere in their labels
    test.key("Alt+W")
    test.keyEvent("A", true, 1000)
    test.text("a")
    test.keyEvent("A", false, 1010)
    test.match({ test.menu() ~= nil, test.menu() and test.menu().search }, { true, nil }, "the key that opens the menus types nothing")
    test.key("Right")
    test.text("sett")
    test.match(test.menu(), { search = "sett", { label = "Settings", chosen = true } }, "the search in the menu Panel")
    test.key("Escape")
    test.key("Escape")
    test.match(test.menu(), nil, "Escape clears the search, then closes the menu")

    -- Left in File goes round to the last menu, Window, as Right in Panel would open a plugin's submenu. The menu Window's last entry adds
    -- the tool to the system's launcher, or removes it when it is there, and its label says which; a test's tool is in no launcher
    -- (OpenECS DESIGN 13.9)
    test.call("ecs.app.menu")
    test.key("Left")
    local window = test.menu()
    test.match(window[#window].label, "Add to launcher", "the launcher's one entry, which says what it would do")
    test.key("Escape")
  end,
}
