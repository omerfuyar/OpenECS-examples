-- a tooltip goes as soon as the pointer leaves its panel, and none shows over a menu of the core; a left click on a grip opens no
-- menu, only a right click does, and the grip takes the pointer from the panel below it
return {
  preset = "preset.lua",
  run = function(test)
    local box = test.rect(1)
    local function state()
      return test.session().workspaces[1].windows[1].panels[1].state
    end
    -- whether a popup shows, such as a tooltip
    local function popup()
      return (pcall(test.popup, 1))
    end
    local button = state().rects.button
    local x, y = box.x + button.x + button.width / 2, box.y + button.y + button.height / 2

    -- the button's tooltip shows once the pointer rests on it, and goes at once when the pointer leaves the panel for the title bar
    test.move(x, y)
    test.wait(0.7)
    test.match({ state().tip, popup() }, { "button", true }, "the tooltip shows")
    test.move(x, box.y - 10)
    test.match({ state().tip or "none", not popup() }, { "none", true }, "the tooltip goes when the pointer leaves the panel")

    -- a pointer that leaves before the tooltip shows leaves no tooltip to show later, as when it leaves the OS window
    test.move(x, y)
    test.move(x, box.y - 10)
    test.wait(0.7)
    test.match(not popup(), true, "no tooltip shows after the pointer left")

    -- a menu of the core that the keys open takes the pointer, so the tooltip that waited shows not over it
    test.move(x, y)
    test.key("Alt+W")
    test.key("A")
    test.wait(0.7)
    test.match({ test.menu() ~= nil, not popup() }, { true, true }, "no tooltip over the core's menu")
    test.key("Escape")

    -- a left click on the grip opens no menu; a right click opens the panel's menu, with no tooltip over it
    local gripX, gripY = box.x + box.width / 2, box.y + 4
    test.move(gripX, gripY)
    test.click(gripX, gripY)
    test.match(test.menu() == nil, true, "a left click on the grip opens no menu")
    test.move(x, y)
    test.move(gripX, gripY)
    test.click(gripX, gripY, 3)
    test.wait(0.7)
    test.match({ test.menu() ~= nil, not popup() }, { true, true }, "a right click on the grip opens the panel's menu, with no tooltip")
    test.key("Escape")
  end,
}
