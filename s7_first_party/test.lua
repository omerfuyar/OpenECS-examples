-- the panel list shows every panel type of the tool's plugins, and opens the chosen one where the focused panel is

-- a panel of a type in the main window's layout, if one is open
local function find(test, type)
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

-- how many panels of a type the main window's layout holds
local function count(test, type)
  local function search(node)
    local found = 0

    for _, panel in ipairs(node.panels or {}) do
      found += (panel.type == type and 1 or 0)
    end

    for _, child in ipairs(node) do
      found += search(child)
    end

    return found
  end

  return search(test.session().workspaces[1].windows[1])
end

return {
  preset = "preset.lua",
  run = function(test)
    -- the panel list binds itself to Alt+W, then .
    test.key("Alt+W")
    test.key(".")
    local list = assert(find(test, "panels.list"), "the panel list is open")

    -- the types are listed by plugin, then by title, and the list leaves itself out: the launcher's list, the spacer, settings' window,
    -- then shapes' frame and square
    test.match(list.state.selected, "launcher.list", "the first type")
    test.key("Down")
    test.match(find(test, "panels.list").state.selected, "panels.spacer", "after Down")

    -- Return opens a panel of the chosen type in the group of the panel that had the focus: a spacer, which fills a place in the
    -- layout with the theme's panel colour alone, so its middle is that colour too
    test.key("Return")
    local spacer = assert(find(test, "panels.spacer"), "the spacer opened")
    test.match(test.panel(spacer.id).title, "Spacer", "the spacer's title")
    local rect = test.rect(spacer.id)
    test.match(test.pixel(rect.x + 8, rect.y + 8), test.setting("ecs.colorPanel"), "the spacer's colour")
    test.match(test.pixel(rect.x + rect.width / 2, rect.y + rect.height / 2), test.setting("ecs.colorPanel"), "the spacer's middle")

    -- the list keeps the type it chose; a type chosen now opens where the spacer is
    test.key("Alt+W")
    test.key(".")
    test.key("Down")
    test.key("Down")
    test.match(find(test, "panels.list").state.selected, "shapes.frame", "after Down twice")
    test.key("Return")
    test.match(find(test, "shapes.frame"), { type = "shapes.frame" }, "the frame opened")

    -- every tool has the launcher: Alt+W, then /, opens its list of presets and sessions, and a second time gives it the focus
    test.key("Alt+W")
    test.key("/")
    test.match(find(test, "launcher.list") ~= nil, true, "the launcher opened")
    test.key("Alt+W")
    test.key("/")
    test.match(count(test, "launcher.list"), 1, "one launcher")
  end,
}
