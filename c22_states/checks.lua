-- the checks of the diagram, which the Lua plugin and the C plugin pass alike: a box without a title, arrows between boxes whose labels stand apart, a loop
-- on a box's top, choosing and opening an arrow, a drag from a box's edge that makes an arrow, a loop or a new box, moving a box with its arrows, and Delete.
-- number is the panel's workspace's number
return function(test, number)
  local function state()
    return test.panel(number).test
  end

  local panel = test.rect(number)

  -- the place of a part of a box or an arrow's label in the window, across and down it from its top left
  local function at(id, across, down)
    local rect = state().rects[id]
    return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height * (down or 0.5)
  end

  local function middle(id)
    local rect = state().rects[id]
    return rect.x + rect.width / 2, rect.y + rect.height / 2
  end

  -- a drag from a box's edge to a place
  local function connect(id, toX, toY)
    local x, y = at(id, 1, 0.5)
    test.drag(x - 2, y, toX, toY)
  end

  -- the labels of two arrows between the same boxes do not lie on each other, and a single arrow's is between its boxes; a loop's is over its box
  local rects = state().rects
  test.match(math.abs(rects.push.y - rects.pull.y) >= rects.push.height, true, "the labels of push and pull stand apart")
  local pushX = middle("push")
  local closedX, closedY = middle("closed")
  local openX = middle("open")
  test.match(pushX > closedX and pushX < openX, true, "push is between its boxes")
  local lockX, lockY = middle("lock")
  test.match({ math.abs(lockX - closedX) < 2, lockY > closedY }, { true, true }, "lock is below closed")
  test.match(rects.knock.y + rects.knock.height <= rects.closed.y, true, "the loop is over its box")

  -- a click on an arrow's label, or on its line, chooses it, and a double click opens it
  test.click(at("lock"))
  test.match(state().chosen, { "lock" }, "a click on a label chooses the arrow")
  local x, y = at("push")
  test.click(x, y, 1, "Ctrl")
  test.match(state().chosen, { "lock", "push" }, "Ctrl adds an arrow")
  test.click(at("board", 0.9, 0.9))
  test.match(state().chosen, {}, "a click beside them chooses none")
  local fromX, fromY = at("lock", 0.5, 0)
  test.click(fromX, fromY - 8)
  test.match(state().chosen, { "lock" }, "a click on a line chooses the arrow")
  test.click(at("board", 0.9, 0.9))
  test.click(at("pull"))
  test.click(at("pull"))
  test.match(state().opened, "pull", "a double click opens an arrow")

  -- a drag from a box's edge to another box makes an arrow, to the same box a loop, and beside the boxes a new box; a click on an edge only chooses
  connect("locked", at("open"))
  test.match(state().events[5], "event1: locked>open", "a drag from an edge to a box")
  test.press(at("open", 1, 0.5))
  test.move(at("open", 1.5, 0.5))
  test.move(at("open"))
  test.release(at("open"))
  test.match(state().events[6], "event2: open>open", "a drag back to its own box is a loop")
  connect("open", at("board", 0.5, 0.9))
  test.match({ state().events[7], state().places.state3 ~= nil }, { "event3: open>state3", true }, "a drag beside the boxes makes one")
  local count = #state().events
  test.click(at("open", 1, 0.5))
  test.match({ state().chosen, #state().events }, { { "open" }, count }, "a click on an edge chooses the box")
  connect("open", panel.x + panel.width / 2, panel.y - 8)
  test.match(#state().events, count, "an arrow let go outside the board is given up")

  -- a drag of a box's middle moves it, and its arrows go along
  local before = state().rects.push.x
  x, y = at("open")
  test.drag(x, y, x + 64, y + 32)
  test.match(state().places.open, { x = 464, y = 192 }, "a drag of the middle moves the box")
  test.match(state().rects.push.x > before, true, "the arrows go along")

  -- Delete takes a chosen arrow away, and with a box its arrows
  test.click(at("lock"))
  test.key("Delete")
  test.match(state().events[3], "knock: closed>closed", "Delete takes an arrow away")
  test.click(at("open"))
  test.key("Delete")
  test.match(state().events, { "knock: closed>closed" }, "Delete takes a box away with its arrows")
end
