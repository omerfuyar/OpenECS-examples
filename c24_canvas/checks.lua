-- the checks of the picture, which the Lua plugin and the C plugin pass alike: it shows whole in the middle at first, by a whole zoom; the wheel zooms around
-- the pointer, across it moves, as the middle button and a drag with Alt do, never out of view; a click finds its pixel at every zoom; and F shows it whole
-- again. number is the panel's workspace's number
return function(test, number)
  local WIDTH, HEIGHT = 10, 6

  local function room()
    return test.panel(number).test.room
  end

  local function rows()
    return test.panel(number).test.rows
  end

  local panel = test.rect(number)

  -- a place of the picture in the window, and the place of the picture that a place of the window shows
  local function at(x, y)
    local now = room()
    return panel.x + now.x + (x - now.left) * now.zoom, panel.y + now.y + (y - now.top) * now.zoom
  end

  local function shown(x, y)
    local now = room()
    return (x - panel.x - now.x) / now.zoom + now.left, (y - panel.y - now.y) / now.zoom + now.top
  end

  local function near(haveX, haveY, wantedX, wantedY, what)
    local off = math.max(math.abs(haveX - wantedX), math.abs(haveY - wantedY)) * room().zoom
    test.match(off <= 2, true, ("%s: it is off by %.1f pixels"):format(what, off))
  end

  -- whole, in the middle, as large as it may be
  local first = room()
  test.match(first.zoom % 1, 0, "a whole zoom")
  near(first.left + first.width / first.zoom / 2, first.top + first.height / first.zoom / 2, WIDTH / 2, HEIGHT / 2, "the picture is in the middle")
  test.match({ first.width / first.zoom >= WIDTH, first.height / first.zoom >= HEIGHT }, { true, true }, "all of it shows")

  -- the plugin drew it there: a painted pixel, and one beside it
  local red, field = test.pixel(at(3.5, 1.5)), test.pixel(at(0.5, 0.5))
  test.match(red ~= field, true, "a painted pixel differs from an empty one")

  -- the wheel zooms in by whole numbers, and what is under the pointer stays there
  local x, y = at(7.5, 2.5)
  test.wheel(x, y, 1)
  test.match({ room().zoom > first.zoom, room().zoom % 1 }, { true, 0 }, "the wheel zooms in")
  test.wheel(x, y, 2)
  near(7.5, 2.5, (shown(x, y)), (select(2, shown(x, y))), "the place under the pointer stays")
  test.match(test.pixel(x, y), red, "the picture is drawn there")

  -- a click finds its pixel
  test.click(at(0.5, 2.5))
  test.match(rows()[3], "#########.", "a click paints a pixel")
  test.click(at(0.5, 2.5))
  test.match(rows()[3], ".########.", "another takes it away")

  -- the middle button, and a drag with Alt, move it, and paint nothing
  local left, top = room().left, room().top
  test.press(x, y, 2)
  test.move(x + 30, y + 20)
  test.release(x + 30, y + 20, 2)
  near(room().left, room().top, left - 30 / room().zoom, top - 20 / room().zoom, "the middle button moves it")
  left, top = room().left, room().top
  test.press(x, y, 1, "Alt")
  test.move(x - 30, y - 20)
  test.release(x - 30, y - 20, 1)
  near(room().left, room().top, left + 30 / room().zoom, top + 20 / room().zoom, "a drag with Alt moves it")
  test.match(rows()[3], ".########.", "the drags paint nothing")

  -- Shift turns the wheel across
  left, top = room().left, room().top
  test.wheel(x, y, -1, "Shift")
  test.match({ room().left ~= left, math.abs(room().top - top) * room().zoom <= 1 }, { true, true }, "Shift and the wheel move it sideways")

  -- a part of it stays in view
  for _ = 1, 3 do
    test.press(panel.x + 10, panel.y + 40, 2)
    test.move(panel.x + panel.width - 10, panel.y + panel.height - 10)
    test.release(panel.x + panel.width - 10, panel.y + panel.height - 10, 2)
  end

  local now = room()
  test.match({ -now.left * now.zoom < now.width, -now.top * now.zoom < now.height }, { true, true }, "it cannot be moved out of view")

  -- it zooms out to its own size, no further, and F shows it whole again
  test.wheel(x, y, -60)
  test.match(room().zoom, 1, "its least zoom")
  test.key("f")
  test.match({ room().zoom, room().left, room().top }, { first.zoom, first.left, first.top }, "F shows the whole picture")
end
