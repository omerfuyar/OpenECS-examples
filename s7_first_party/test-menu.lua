-- the title bar's menu Panel lists every panel type, in a submenu for each folder of plugins, the tool's by its preset's name and
-- OpenECS's own as std, and in each a submenu for each category, Other last, by mouse and by keys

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

-- the labels of a submenu of Panel, opened from the title bar's first menu by keys, then by choosing each label of the path
local function at(test, ...)
  test.call("ecs.app.menu")
  test.key("Right")
  for _, label in ipairs({ ... }) do
    test.choose(label)
  end
  local found = labels(test)
  for _ = 1, 6 do
    if test.menu() == nil then
      break
    end
    test.key("Escape")
  end
  return found
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(types(test), { "shapes.square" }, "the square alone")

    -- the core's settings file gives the menus File, Panel and Window. A click on Panel opens it: a submenu for the tool's folder,
    -- named as its preset is, and one for OpenECS's own plugins, std
    local panel
    for _, part in ipairs(test.titleBar()) do
      panel = part.label == "Panel" and part.rect or panel
    end
    test.click(panel.x + panel.width / 2, panel.y + panel.height / 2)
    test.match(labels(test), { ["first party"] = true, std = true }, "a submenu for each folder of plugins in the menu Panel")

    -- in each, a submenu for each category that its types name, then Other; each type open in the current workspace marked with a bullet
    test.choose("first party")
    test.match(labels(test), { Shapes = true, Other = true }, "the tool's categories, Other last")
    test.match(test.menu()[#test.menu()].label, "Other", "Other is the last")
    test.choose("Shapes")
    test.match(labels(test), { Square = "\u{2022}" }, "the square, open, in its category")
    for _ = 1, 3 do
      test.key("Escape")
    end
    test.match(test.menu(), nil, "Escape closes each submenu, then the menu")
    test.match(at(test, "first party", "Other"), { Frame = true }, "the frame, of no category, under Other")
    test.match(at(test, "std"), { Layout = true, Tool = true }, "std's categories")
    test.match(at(test, "std", "Tool"), { Settings = true, Panels = true, Launcher = true }, "the first-party panels by their category")

    -- typing searches the submenus: Settings opens the settings window, as no panel of its type is open
    test.call("ecs.app.menu")
    test.key("Right")
    test.text("Settings")
    test.choose("Settings")
    test.match(types(test), { "shapes.square", "settings.window" }, "the settings window opened from the menu Panel")

    -- a type whose panel is open gets the focus, and no second panel opens; its entry is marked
    test.match(at(test, "std", "Tool"), { Settings = "\u{2022}", Panels = true, Launcher = true }, "the open panels are marked")
    test.call("ecs.app.menu")
    test.key("Right")
    test.text("Square")
    test.choose("Square")
    test.match(types(test), { "shapes.square", "settings.window" }, "the square's panel is focused, not opened again")

    -- closing a panel and choosing it from Panel opens it again in the current workspace
    test.call("ecs.layout.close")
    test.match(types(test), { "settings.window" }, "the square closed")
    test.call("ecs.app.menu")
    test.key("Right")
    test.choose("first party")
    test.choose("Shapes")
    test.choose("Square")
    test.match(types(test), { "settings.window", "shapes.square" }, "reopened from the menu Panel")

    -- in another workspace, openOrFocus and the menu Panel open a new panel there rather than jumping back to workspace 1
    test.call("ecs.workspace.switch2")
    test.match(test.session().currentWorkspace, 2, "in workspace 2")
    test.match(at(test, "first party", "Shapes"), { Square = true }, "workspace 2 shows no open marks")
    test.call("ecs.app.menu")
    test.key("Right")
    test.choose("first party")
    test.choose("Shapes")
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
