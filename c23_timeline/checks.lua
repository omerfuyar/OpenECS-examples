-- the checks of the song, which the Lua plugin and the C plugin pass alike: the whole song shows at first; a press on the ruler, a drag along it and a
-- press on the song go to a time; a drag of a mark's flag moves the mark, and Escape puts it back; the wheel moves along and zooms around the pointer, the
-- middle button moves the view, and F shows the whole song again. number is the panel's workspace's number
return function(test, number)
  local function state()
    return test.panel(number).test
  end

  local panel = test.rect(number)

  -- the place of a time in the window, and a height in a part of the strip: "ruler", "room", or a mark's id for its flag
  local function place(time, part)
    local now = state()
    local rects = now.rects
    local y = part == "ruler" and rects.strip.y + 5 or rects[part or "room"].y + rects[part or "room"].height / 2
    return panel.x + rects.strip.x + (time - now.left) * now.zoom, panel.y + y
  end

  -- a place on a mark's flag
  local function flag(id)
    local rect = state().rects[id]
    return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
  end

  local function near(have, wanted, what)
    test.match(math.abs(have - wanted) < 2 / state().zoom + 0.01, true, ("%s: %.3f, not %.3f"):format(what, have, wanted))
  end

  -- the whole song shows, with room at its ends, and the plugin drew its bars into the room under the ruler and the marks' row
  local first = state()
  test.match({ first.left < 0, first.left + first.rects.strip.width / first.zoom > 90, first.drawn }, { true, true, true }, "the whole song shows")
  test.match(first.rects.room.y > first.rects.chorus.y + first.rects.chorus.height - 2, true, "the room is under the marks")

  -- the flags stand at their times, the end's before it, and the first mark's flag does not cover the next
  test.match({ math.abs(first.rects.chorus.x + panel.x - place(40)) < 3, math.abs(first.rects["end"].x + first.rects["end"].width + panel.x - place(80)) < 4 },
    { true, true }, "the flags' places")

  -- a mark's line goes down over the bars
  local lineX, lineY = place(40)
  local onLine = false

  for dx = -2, 2 do
    onLine = onLine or test.pixel(lineX + dx, lineY) ~= test.pixel(lineX + dx, lineY - 2) or test.pixel(lineX + dx, lineY):upper() == test.pixel(flag("chorus")):upper()
  end

  test.match(onLine, true, "the chorus's line")

  -- a press on the ruler goes to its time, and a drag along it goes on
  test.press(place(50, "ruler"))
  near(state().at, 50, "a press on the ruler")
  test.match(state().dragging, true, "the ruler is held")
  test.move(place(60, "ruler"))
  near(state().at, 60, "a drag along the ruler")
  test.release(place(60, "ruler"))
  test.match(state().dragging, false, "the ruler is let go")

  -- the song itself is the plugin's, which goes to the time of a press
  test.click(place(20, "room"))
  near(state().at, 20, "a press on the song")

  -- a drag of a flag moves its mark by as far, wherever the flag is held; a click moves nothing, and a fixed mark stays
  local x, y = flag("chorus")
  test.click(x, y)
  test.match({ state().marks.chorus, state().pressed, state().submitted }, { 40, "chorus", 0 }, "a click on a flag")
  test.press(x, y)
  test.move(x + 5 * state().zoom, y)
  near(state().marks.chorus, 45, "the mark follows the drag")
  test.release(x + 5 * state().zoom, y)
  near(state().marks.chorus, 45, "the mark stays where it is let go")
  test.match(state().submitted, 1, "the drag ended once")
  x, y = flag("start")
  test.drag(x, y, x + 100, y)
  test.match(state().marks.start, 0, "a fixed mark")

  -- Escape during the drag puts it back
  local was = state().marks.chorus
  x, y = flag("chorus")
  test.press(x, y)
  test.move(x + 80, y)
  test.match(state().marks.chorus > was, true, "the mark is dragged")
  test.key("Escape")
  test.release(x + 80, y)
  test.match(state().marks.chorus, was, "Escape puts the mark back")

  -- a mark stays on the song
  x, y = flag("end")
  test.drag(x, y, x + 4000, y)
  test.match(state().marks["end"], 90, "a mark ends at the song's end")

  -- Ctrl and the wheel zoom around the pointer, the wheel moves along the song, and the middle button moves it with the pointer
  local before = state().zoom
  x, y = place(40)
  test.wheel(x, y, 5, "Ctrl")
  test.match(state().zoom > before * 2, true, "Ctrl and the wheel zoom in")
  near((x - panel.x - state().rects.strip.x) / state().zoom + state().left, 40, "the time under the pointer stays")
  before = state().left
  test.wheel(x, y, -2)
  test.match(state().left > before, true, "the wheel moves along")
  before = state().left
  test.press(x, y, 2)
  test.move(x + 100, y)
  test.release(x + 100, y, 2)
  near(state().left, before - 100 / state().zoom, "the middle button moves the view")
  test.wheel(x, y, 200)
  test.match(state().left < 0, true, "the view ends at the song's start")

  -- F shows it whole again
  test.key("f")
  test.match({ state().zoom, state().left }, { first.zoom, first.left }, "F shows the whole song")
end
