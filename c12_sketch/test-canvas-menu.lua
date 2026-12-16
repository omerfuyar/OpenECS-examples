-- a right press on a canvas opens its menu, in C and in Lua; the menu takes the release, and however it closes, by an entry, by Escape or
-- by a press outside it, a right press on the other canvas then opens that canvas's menu, and a left drag draws on it
return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch3")
    local canvases = test.session().workspaces[3].windows[1][1]
    local c, lua = canvases[1].panels[1].id, canvases[2].panels[1].id

    local function strokes(index)
      return #test.session().workspaces[3].windows[1][1][index].panels[1].state.strokes
    end

    -- a right press and release in a canvas opens a menu at the pointer, with the canvas's functions
    local function open(id, message)
      local rect = test.rect(id)
      local x, y = rect.x + 60, rect.y + 80
      test.press(x, y, 3)
      test.release(x, y, 3)
      local menu = test.menu()
      test.match(menu and { menu[1].label, menu[2].label } or {}, { "Clear the canvas", "Export the canvas as an image" }, message)
      test.match({ math.abs(menu.rect.x - x) <= 1, math.abs(menu.rect.y - y) <= 1 }, { true, true }, message .. ", at the pointer")
    end

    -- a left drag draws a stroke on a canvas
    local function draw(id, index, message)
      local before = strokes(index)
      local rect = test.rect(id)
      test.drag(rect.x + 40, rect.y + 40, rect.x + 120, rect.y + 90)
      test.match(strokes(index), before + 1, message)
    end

    -- the C canvas's menu, closed by its entry, which clears the canvas, an empty one without asking
    open(c, "the C canvas's menu")
    test.choose("Clear the canvas")
    test.match({ test.menu(), test.dialog() }, { nil, nil }, "the entry closes the menu")

    -- the Lua canvas's menu, closed by Escape; then the C canvas draws
    open(lua, "the Lua canvas's menu after the C canvas's entry")
    test.key("Escape")
    test.match(test.menu(), nil, "Escape closes the menu")
    draw(c, 1, "a stroke on the C canvas after the Lua canvas's menu")

    -- the C canvas's menu, closed by a press on the Lua canvas, which does nothing else; then the Lua canvas's menu opens, and it draws
    open(c, "the C canvas's menu after Escape")
    local rect = test.rect(lua)
    test.click(rect.x + rect.width - 20, rect.y + rect.height - 20)
    test.match({ test.menu(), strokes(2) }, { nil, 0 }, "a press outside closes the menu and draws nothing")
    open(lua, "the Lua canvas's menu after a press outside")
    test.key("Escape")
    draw(lua, 2, "a stroke on the Lua canvas after the C canvas's menu")
  end,
}
