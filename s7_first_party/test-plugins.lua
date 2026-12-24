-- the plugin list disables and enables plugins while the tool runs: a disabled plugin's panels wait as placeholders, and come back when it is enabled

local find

-- chooses a plugin in the plugin list with the keys of its search, which Ctrl+F gives them, as Return leaves the search: down through the
-- sections, then up
local function choose(test, name)
  test.key("Ctrl+F")

  for _, key in ipairs({ "Down", "Up" }) do
    for _ = 1, 100 do
      local before = find(test, "plugins.list").state.selected

      if before == name then
        return
      end

      test.key(key)

      if find(test, "plugins.list").state.selected == before then
        break
      end
    end
  end

  error("the plugin list has no " .. name)
end

-- Return in the search enables or disables the chosen plugin; it leaves the search, so Ctrl+F gives it the keys first
local function press(test)
  test.key("Ctrl+F")
  test.key("Return")
end

-- a panel of a type in the main window's layout, if one is open
function find(test, type)
  local function search(node)
    for _, panel in ipairs(node.panels or {}) do
      if panel.type == type then
        return panel
      end
    end

    for _, child in ipairs(node) do
      local found = search(child)

      if found then
        return found
      end
    end
  end

  return search(test.session().workspaces[1].windows[1])
end

-- the open panel of a type, as test.panel gives it
local function panelOf(test, type)
  for i = 1, #test.panels() do
    if test.panel(i).type == type then
      return test.panel(i)
    end
  end
end

return {
  preset = "preset-plugins.lua",
  run = function(test)
    -- the plugin list binds itself to Alt+W, then ;
    test.key("Alt+W")
    test.key(";")
    assert(find(test, "plugins.list"), "the plugin list is open")
    -- in its search, Up and Down choose a plugin, and Return enables or disables it, as its buttons do


    -- the list holds every plugin in the plugin folders, by name; its keys choose one
    choose(test, "shapes")
    test.match(find(test, "plugins.list").state.selected, "shapes", "the chosen plugin")
    test.match(panelOf(test, "shapes.square"), { title = "Square, #A3BE8C", fault = nil }, "the square before")

    -- badges needs shapes, so shapes stays enabled until badges is disabled; then their panels wait as placeholders, and the session lists them
    press(test)
    test.match(test.session().disabled, {}, "shapes stays, as badges needs it")
    choose(test, "badges")
    press(test)
    choose(test, "shapes")
    press(test)
    test.match(test.session().disabled, { "shapes", "badges" }, "badges, then shapes")
    assert(panelOf(test, "shapes.square").fault, "the square is a placeholder")
    assert(panelOf(test, "badges.badge").fault, "the badge is a placeholder")

    -- a placeholder whose type is missing cannot be restarted from the panel menu
    local plugins = test.rect(find(test, "plugins.list").id)
    test.click(plugins.x + 20, plugins.y - 12, 3)
    local restart
    for _, entry in ipairs(test.menu() or {}) do
      if entry.label == "Restart" then
        restart = entry
      end
    end
    test.match(restart and restart.enabled, false, "Restart is disabled on a missing-type placeholder")
    test.key("Escape")

    -- its card has only Close, and the colour of a panel, as the user disabled the plugin and nothing failed
    test.click(plugins.x + 20, plugins.y - 12)
    local square = panelOf(test, "shapes.square")
    local place = test.rect(find(test, "shapes.square").id)
    test.match({ #square.buttons, square.buttons[1] }, { 1, { label = "Close", keys = "Alt+W, X", enabled = true } }, "the card of a disabled plugin")
    test.match(test.pixel(place.x + place.width - 4, place.y + place.height - 4), test.setting("ecs.colorPanel"), "its colour")
    test.key("Alt+W")
    test.key(";")

    -- Return again enables shapes alone, and the square comes back
    press(test)
    test.match(test.session().disabled, { "badges" }, "badges stays disabled")
    test.match(panelOf(test, "shapes.square"), { title = "Square, #A3BE8C", fault = nil }, "the square after")

    -- enabling badges enables the plugins it needs, and the badge comes back
    choose(test, "badges")
    press(test)
    test.match(test.session().disabled, {}, "no plugin is disabled")
    test.match(panelOf(test, "badges.badge"), { title = "Badge", fault = nil }, "the badge after")

    -- each standard plugin registers the same things again when it is enabled again; the plugin list needs ui, draw, gpu, image and fs, which image reads its kinds of file with, so they stay
    for _, name in ipairs({ "audio", "cglm", "compress", "gamepad", "gltf", "hash", "launcher", "mixer", "net", "notify", "panels", "parse", "process", "settings", "sqlite", "textgrid", "web", "regex", "markdown", "syntax", "video" }) do
      choose(test, name)
      press(test)

      -- a plugin that another needs stays enabled, such as mixer, which audio needs; the others are disabled, then enabled again
      if test.session().disabled[1] then
        test.match(test.session().disabled, { name }, name .. " is disabled alone")
        press(test)
      end

      test.match(test.session().disabled, {}, name .. " is enabled")
    end

    -- a plugin that fails when it is enabled is reported and stays disabled, so the session lists it
    choose(test, "broken")
    press(test)
    test.match(test.session().disabled, { "broken" }, "the plugin that failed stays disabled")
  end,
}
