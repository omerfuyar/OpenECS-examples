-- the checks of the counters, which the Lua plugin and the C plugin pass alike; number is the panel's and its workspace's number, and count(name)
-- gives a counter's number as the plugin keeps it

return function(test, number, count)
  local panel = test.rect(number)

  -- what a test reads of the panel, its testState, as the panel saves nothing of its own
  local function state()
    return test.panel(number).test
  end

  local function at(id, across, down)
    local rect = state().rects[id]
    return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height * (down or 0.5)
  end

  -- ui.scope gives the elements of each counter ids of their own, so two "add" buttons stand apart, and no id is a misuse
  test.match({ state().rects["first.add"] ~= nil, state().rects["second.add"] ~= nil }, { true, true }, "each counter's button has its scope's id")
  test.click(at("first.add"))
  test.click(at("first.add"))
  test.click(at("second.add"))
  test.match({ count("first"), count("second") }, { 2, 1 }, "each counter keeps its own number in ui.state")
  test.match(#test.misuses(), 0, "no id is two elements'")

  -- disabled passes down the tree: a locked counter's button is dimmed and takes no click
  test.click(at("locked"))
  test.click(at("second.add"))
  test.match(count("second"), 1, "a button inside a disabled column takes no click")
  test.click(at("locked"))
  test.click(at("second.add"))
  test.match(count("second"), 2, "the button takes clicks again")

  -- folding only hides: a counter in a section inside another goes on from its number, whichever of the two was closed, and however often the panel
  -- was drawn meanwhile
  for place, id in ipairs({ "more:heading", "deeper:heading" }) do
    test.click(at("third.add"))
    test.click(at(id))
    test.match(state().rects["third.add"], nil, "the closed section " .. place .. " hides the third counter")
    test.click(at("locked"))
    test.click(at("locked"))
    test.match(count("third"), place, "the third counter keeps its number in the closed section " .. place)
    test.click(at(id))
    test.match({ state().rects["third.add"] ~= nil, count("third") }, { true, place }, "the third counter goes on from its number")
  end

  -- a counter that a draw no longer shows loses its state, so it starts again at 0 when it comes back; so does one in a closed section, as the
  -- section goes too
  test.click(at("more:heading"))
  test.click(at("others"))
  test.match(state().rects["second.add"], nil, "the other counters are hidden")
  test.click(at("others"))
  test.click(at("more:heading"))
  test.match({ count("second"), count("third") }, { 0, 0 }, "the counters that came back start again")
  test.match(count("first"), 2, "the first counter keeps its number")

  -- a drag of a counter's heading puts it on the side of the other that the pointer is over, which a line marks; the click that starts it does not
  -- fold the counter, and a drop on itself changes nothing. The drop needs the counter's section, which is under its heading's row
  local function firstIsAbove()
    return state().rects["first.count"].y < state().rects["second.card:heading"].y
  end

  local fromX, fromY = at("first.card:heading")
  local toX, toY = at("second.add")
  test.match(firstIsAbove(), true, "the first counter is above the second")
  test.drag(fromX, fromY, toX, toY)
  test.match(firstIsAbove(), false, "a drop on the lower half of the second puts the first after it")
  fromX, fromY = at("first.card:heading")
  toX, toY = at("second.card:heading")
  test.drag(fromX, fromY, toX, toY)
  test.match(firstIsAbove(), true, "a drop on the upper half of the second puts the first before it")
  fromX, fromY = at("first.card:heading")
  test.drag(fromX, fromY, at("first.add"))
  test.match({ firstIsAbove(), count("first") }, { true, 2 }, "a drop on itself changes nothing")

  -- a disabled counter does not drag
  test.click(at("locked"))
  fromX, fromY = at("first.card:heading")
  test.drag(fromX, fromY, at("second.add"))
  test.match(firstIsAbove(), true, "a locked counter stays")
  test.click(at("locked"))

  -- a drop anywhere on a property's row reaches its onDrop, on the label too; onDragOver refuses two files, so they land nowhere
  local x, y = at("file", 0.1)
  test.dropFiles(x, y, { "/home/someone/notes.txt" })
  test.match(state().file, "/home/someone/notes.txt", "a file dropped on the property's label")
  test.dropFiles(x, y, { "/a.txt", "/b.txt" })
  test.match(state().file, "/home/someone/notes.txt", "onDragOver refuses two files, and says why, so they pass to no element around")

  -- a counter takes other counters only, so a file dropped on it passes to the column around
  x, y = at("first.count")
  test.dropFiles(x, y, { "/home/someone/list.txt" })
  test.match(state().file, "/home/someone/list.txt", "a file dropped on a counter passes to the column around")

  -- a control with fills grows in the property's controls' part, as a field does; one without keeps its width
  test.match(state().rects.shown.width > state().rects.plain.width * 3, true, "a control with fills grows")

  -- a property's label too long for its part takes a second line, and never a third
  local short, long, longer = state().rects.short.height, state().rects.long.height, state().rects.longer.height
  test.match({ long > short * 1.5, longer == long }, { true, true }, "a long label takes two lines")

  -- beforeEvent takes F2 before ui sees it
  test.click(at("first.count"))
  test.key("F2")
  test.match(state().before, 1, "beforeEvent takes a key first")
end
