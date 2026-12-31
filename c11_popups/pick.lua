-- checks of a colour that the user picks from the screen, which the tests of the picker in Lua and in C share (OpenECS DESIGN 7.7): the next
-- click takes the colour under it, and Escape or another button takes none. While a test runs, the user picks in the tool's own windows.
-- plugin is the picker's plugin, picker or picker_c
return function(test, plugin)
  local FIRST = test.pixel(test.rect(1).x + 5, test.rect(1).y + 100) -- the panel's colour before
  local bar = test.titleBar()[1].rect
  local x, y = bar.x + bar.width + 5, bar.y + 2 -- the title bar, beside its first menu
  local color = test.pixel(x, y)
  assert(color ~= FIRST, "the title bar has another colour than the panel")

  local function shown()
    return test.pixel(test.rect(1).x + 5, test.rect(1).y + 100)
  end

  -- a cancelled pick changes nothing, and the click that cancels it reaches no panel, whose menu it would open
  test.call(plugin .. ".pick")
  test.move(x, y)
  test.key("Escape")
  test.match(shown(), FIRST, "Escape cancels")
  test.call(plugin .. ".pick")
  test.click(test.rect(1).x + 200, test.rect(1).y + 100, 3)
  test.match({ shown(), (pcall(test.popup, 1)) }, { FIRST, false }, "the right button cancels")

  -- an open popup is off the screen while the user picks, so what it covers can be picked, and shows again after
  test.call(plugin .. ".find")
  local finder = test.popup(1)
  local underX, underY = finder.x + finder.width - 4, finder.y + finder.height - 4
  assert(test.pixel(underX, underY) ~= FIRST, "the finder covers the panel")
  test.call(plugin .. ".pick")
  test.wait(0)
  test.match(test.pixel(underX, underY), FIRST, "the finder is gone from the window before the pointer moves")
  test.click(underX, underY)
  test.match(shown(), FIRST, "the panel's own colour, which the finder covered")
  test.match(test.popup(1), finder, "the finder shows again")
  test.key("Escape")

  -- a second pick takes the first one's place, and one key ends it
  test.call(plugin .. ".pick")
  test.wait(0)
  test.call(plugin .. ".pick")
  test.wait(0)
  test.key("Escape")
  test.match(shown(), FIRST, "Escape cancels the second pick")
  test.click(test.rect(1).x + 200, test.rect(1).y + 100, 3)
  assert(test.popup(1), "no pick waits any more, so a click opens the panel's menu")
  test.key("Escape")

  test.call(plugin .. ".pick")
  test.click(x, y)
  test.match(shown(), color, "the colour of the title bar")
end
