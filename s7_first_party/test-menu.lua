-- the title bar's menu Tools holds what the standard plugins add, by mouse and by keys

-- the types of the panels of the main window
local function types(test)
  local found = {}

  for _, panel in ipairs(test.panels()) do
    found[#found + 1] = panel.type
  end

  return found
end

return {
  preset = "preset.lua",
  run = function(test)
    test.match(types(test), { "shapes.square" }, "the square alone")

    -- the title bar's menu Tools holds what the standard plugins add, by their labels: the launcher, the panel list, then the settings window.
    -- A click on its part opens it with its first entry chosen
    local tools
    for _, part in ipairs(test.titleBar()) do
      tools = part.label == "Tools" and part.rect or tools
    end
    test.click(tools.x + tools.width / 2, tools.y + tools.height / 2)
    test.match(test.menu(), { { label = "Open Launcher", chosen = true }, { label = "Open Panels" }, { label = "Open Settings" } },
      "the menu Tools")
    test.choose("Open Settings")
    test.match(types(test), { "shapes.square", "settings.window" }, "the settings window opened from the menu Tools")

    -- ecs.app.menu opens the title bar's first menu, File, with keys; Right goes to the next menu, Window, then Tools
    test.call("ecs.app.menu")
    test.key("Right")
    test.key("Right")
    test.choose("Open Panels")
    test.match(types(test), { "shapes.square", "settings.window", "panels.list" }, "the panel list opened from the menu Tools")

    -- the key after the prefix that opens the menus types nothing into their search: a key's text comes between its press and its release
    -- (OpenECS DESIGN 4.6). Then typing searches the open menu, Tools here, whose entries hold the text anywhere in their labels
    test.key("Alt+W")
    test.keyEvent("A", true, 1000)
    test.text("a")
    test.keyEvent("A", false, 1010)
    test.match({ test.menu() ~= nil, test.menu() and test.menu().search }, { true, nil }, "the key that opens the menus types nothing")
    test.key("Right")
    test.key("Right")
    test.text("set")
    test.match(test.menu(), { search = "set", { label = "Open Settings", chosen = true } }, "the search in the menu Tools")
    test.key("Escape")
    test.key("Escape")
    test.match(test.menu(), nil, "Escape clears the search, then closes the menu")

    -- the menu Window's last entry adds the tool to the system's launcher, or removes it when it is there, and its label says which;
    -- a test's tool is in no launcher (OpenECS DESIGN 13.9)
    test.call("ecs.app.menu")
    test.key("Right")
    local window = test.menu()
    test.match(window[#window].label, "Add to launcher", "the launcher's one entry, which says what it would do")
    test.key("Escape")
  end,
}
