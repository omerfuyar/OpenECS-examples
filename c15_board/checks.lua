-- the checks of the board, which the Lua plugin and the C plugin pass alike: blocks at their places, choosing with a click, Ctrl and a
-- rectangle, moving blocks with a drag and the arrows, a frame that moves with the blocks inside it and that its corner sizes, wiring pins, zooming, moving, sliding with Shift and the wheel and fitting the view, a field in a zoomed block, Tab between the chosen blocks' fields, which submits as a press elsewhere does, the
-- show's picture, made in memory, whose pixels change with what it gets, as wide as its block, a zoomed text that stays inside its width, a
-- dropdown whose choices open at the board's zoom and close when the board zooms, and an eye in a block's title that hides the picture.
-- number is the panel's workspace's number
return function(test, number)
  local function state()
    return test.panel(number).test
  end

  local panel = test.rect(number)

  -- the place of a part of an element in the window, across and down it from its top left
  local function at(id, across, down)
    local rect = state().rects[id]
    return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height * (down or 0.5)
  end

  -- a place on the board, by its view at zoom 1 from the board's top left
  local function onBoard(x, y)
    local board = state().rects.board
    return panel.x + board.x + x, panel.y + board.y + y
  end

  -- the show's picture: its middle is the grey of what the show gets, and it fills the block's width, less its padding, as a square
  local function picture(grey, name)
    local box, block = state().rects["show:picture"], state().rects.show
    test.match({ test.pixel(at("show:picture", 0.5, 0.5)), box.width > block.width * 0.7, math.abs(box.height - box.width) < 1 }, { grey, true, true }, name)
  end

  -- each block is at its place on the board, where the view at its start shows the board's 0, 0 at its top left
  local board, add = state().rects.board, state().rects.add
  test.match({ add.x - board.x, add.y - board.y }, { 240, 80 }, "a block at its place")
  test.match(state().shown, 2, "the wired show gets the first number")
  picture("#333333", "the picture of the first number")

  -- a click on a block chooses it alone, Ctrl adds another or takes it out, and a click beside the blocks chooses none
  test.click(at("add", 0.5, 0.1))
  test.match(state().chosen, { "add" }, "a click chooses a block")
  local x, y = at("one", 0.5, 0.1)
  test.click(x, y, 1, "Ctrl")
  test.match(state().chosen, { "add", "one" }, "Ctrl adds a block")
  test.click(x, y, 1, "Ctrl")
  test.match(state().chosen, { "add" }, "Ctrl takes a chosen block out")
  test.click(onBoard(600, 400))
  test.match(state().chosen, {}, "a click beside the blocks chooses none")

  -- a drag beside the blocks draws a rectangle, which chooses the blocks it touches, and with Shift adds them to the chosen ones
  local fromX, fromY = onBoard(8, 8)
  local toX, toY = onBoard(140, 300)
  test.drag(fromX, fromY, toX, toY)
  test.match(state().chosen, { "one", "two" }, "a rectangle chooses the blocks it touches")
  test.click(at("show", 0.5, 0.1))
  fromX, fromY = onBoard(8, 8)
  toX, toY = onBoard(60, 60)
  test.drag(fromX, fromY, toX, toY, "Shift")
  test.match(state().chosen, { "one", "show" }, "Shift adds the rectangle's blocks to the chosen ones")

  -- a drag of a block moves the chosen blocks with it when it is one of them, its place on the grid, and gives the places once, at the release
  x, y = at("one", 0.5, 0.1)
  test.drag(x, y, x + 50, y + 30)
  test.match({ state().places.one, state().places.show, state().moves }, { { x = 80, y = 64 }, { x = 480, y = 128 }, 1 }, "a drag moves the chosen blocks")
  test.match(state().chosen, { "one", "show" }, "the moved blocks stay chosen")
  -- a press on one of several chosen blocks keeps them, and chooses it alone once it is released without a move
  test.press(at("show", 0.5, 0.1))
  test.match(state().chosen, { "one", "show" }, "a press on a chosen block keeps the others")
  test.release(at("show", 0.5, 0.1))
  test.match(state().chosen, { "show" }, "a click on a chosen block chooses it alone")
  -- the arrows move the chosen blocks a grid's step
  test.key("Right")
  test.key("Down")
  test.match({ state().places.show, state().moves }, { { x = 496, y = 144 }, 3 }, "the arrows move the chosen blocks")

  -- a double click on a block, or Return, opens it
  test.click(at("add", 0.5, 0.1))
  test.click(at("add", 0.5, 0.1))
  test.match(state().opened, "add", "a double click opens a block")

  -- a frame is behind the blocks: a click on its title chooses it, a drag of its title moves it with the blocks wholly inside it, on the
  -- grid, and a drag of its corner sizes it, each through onMove; a rectangle chooses the blocks, not the frame
  test.match(state().places.adding, { x = 224, y = 32, width = 176, height = 208 }, "a frame at its place and of its size")
  test.click(at("adding:title", 0.9, 0.5))
  test.match(state().chosen, { "adding" }, "a click on a frame's title chooses it")
  x, y = at("adding:title", 0.9, 0.5)
  test.drag(x, y, x + 32, y + 16)
  test.match({ state().places.adding.x, state().places.adding.y, state().places.add }, { 256, 48, { x = 272, y = 96 } },
    "a frame's drag moves it with the blocks inside it")
  local frame = state().rects.adding
  x, y = panel.x + frame.x + frame.width - 4, panel.y + frame.y + frame.height - 4
  test.drag(x, y, x + 48, y + 32)
  test.match(state().places.adding, { x = 256, y = 48, width = 224, height = 240 }, "a drag of a frame's corner sizes it")
  fromX, fromY = onBoard(250, 40)
  toX, toY = onBoard(500, 300)
  test.drag(fromX, fromY, toX, toY)
  test.match(state().chosen, { "add", "show" }, "a rectangle chooses blocks, not the frame behind them")

  -- a drag from an output's pin to an input's wires them: the wire follows the pointer, which shows over the board
  local fromPinX, fromPinY = at("two.value")
  local toPinX, toPinY = at("add.b")
  local midX, midY = (fromPinX + toPinX) / 2, (fromPinY + toPinY) / 2
  -- the wire leaves its end level, so it lies a few pixels before the pointer on the pointer's row; the core draws nothing over the panel
  -- during the drag (OpenECS DESIGN 7.9), so the wire alone changes that pixel, and the pixel the pointer leaves the board's
  local plain, beside = test.pixel(midX - 4, midY), test.pixel(midX, midY + 40)
  test.press(fromPinX, fromPinY)
  test.move(fromPinX + 20, fromPinY)
  test.move(midX, midY)
  test.match({ test.pixel(midX - 4, midY) ~= plain, test.pixel(midX, midY + 40) }, { true, beside },
    "the dragged wire reaches the pointer, and nothing else marks the board")
  test.move(toPinX, toPinY)
  test.release(toPinX, toPinY)
  test.match({ state().wires, state().shown }, { { "add.sum>show.value", "one.value>add.a", "two.value>add.b" }, 5 }, "a wire from an output to an input")
  picture("#808080", "the picture of the sum")
  -- an input refuses a wire from its own block, and says why by the pointer while the wire is over it; one that takes it says nothing
  local sumX, sumY = at("add.sum")
  local ownX, ownY = at("add.a")
  local showX, showY = at("show.value")
  test.press(sumX, sumY)
  test.move(sumX + 20, sumY)
  test.move(ownX, ownY)
  test.match(state().note, "A block cannot wire into itself", "a refused pin says why by the pointer")
  test.move(showX, showY)
  test.match(state().note, nil, "a pin that takes the wire says nothing")
  test.move(ownX, ownY)
  test.key("Escape")
  test.match(state().note, nil, "a cancelled drag takes the note away")
  test.release(ownX, ownY)
  test.match(state().wires, { "add.sum>show.value", "one.value>add.a", "two.value>add.b" }, "and joins nothing")
  -- a right click on a pin takes its wires away
  x, y = at("add.b")
  test.click(x, y, 3)
  test.match({ state().wires, state().shown }, { { "add.sum>show.value", "one.value>add.a" }, 2 }, "a right click takes a pin's wires away")
  picture("#333333", "the picture of the first number again")

  -- the wheel zooms around the pointer: the point under it stays, and the blocks grow
  local width = state().rects.add.width
  x, y = at("add", 0.5, 0.5)
  test.wheel(x, y, 1)
  test.match(math.abs(state().rects.add.width - width * 1.2) < 1, true, "the wheel zooms in")
  local afterX, afterY = at("add", 0.5, 0.5)
  test.match(math.abs(afterX - x) < 1 and math.abs(afterY - y) < 1, true, "the point under the pointer stays")

  -- with Shift, the wheel moves the view sideways, by ui.wheelStep: a turn towards the user shows what is to the right, at the same zoom
  test.wheel(x, y, -1, "Shift")
  local slidX, slidY = at("add", 0.5, 0.5)
  test.match({ math.abs(slidX - (x - 48)) < 1, math.abs(slidY - y) < 1, math.abs(state().rects.add.width - width * 1.2) < 1 }, { true, true, true },
    "Shift and the wheel move the view sideways")
  test.wheel(x, y, 1, "Shift")

  -- a dropdown on the zoomed board opens its choices as wide as it shows, and they close when the board moves under them
  test.click(at("add:how"))
  test.wait()
  local choices, how = test.popup(1), state().rects["add:how"]
  test.match({ math.abs(choices.width - how.width) < 2, math.abs(choices.x - (panel.x + how.x)) < 2 }, { true, true }, "a dropdown's choices at the board's zoom")
  local farX, farY = onBoard(900, 600)
  test.wheel(farX, farY, 1)
  test.wait()
  test.match(pcall(test.popup, 1), false, "a dropdown's choices close when the board zooms")
  test.wheel(farX, farY, -1)
  test.wait()

  -- a field in a zoomed block takes the pointer and the keys where it shows
  test.click(at("two:value", 0.5, 0.5))
  test.click(at("two:value", 0.5, 0.5))
  test.key("Ctrl+A")
  test.text("7")
  test.key("Return")
  x, y = at("two.value")
  test.drag(x, y, at("add.b"))
  test.match(state().shown, 9, "a number typed in a zoomed block")
  picture("#E6E6E6", "the picture in a zoomed block")

  -- Tab gives what a field typed to onSubmit, as Return does, and goes to the next field of the chosen blocks, passing the pins, which
  -- take no keys; Shift+Tab goes back; a press in a field of a chosen block keeps the blocks chosen
  test.click(at("one", 0.5, 0.1))
  x, y = at("two", 0.5, 0.1)
  test.click(x, y, nil, "Ctrl")
  test.click(at("one:value", 0.5, 0.5))
  test.click(at("one:value", 0.5, 0.5))
  test.key("Ctrl+A")
  test.text("3")
  test.key("Tab")
  test.key("Ctrl+A")
  test.text("5")
  test.key("Return")
  test.match({ state().chosen, state().shown }, { { "one", "two" }, 8 }, "Tab submits a field and goes to the next field, past the pins")
  test.key("Shift+Tab")
  test.key("Ctrl+A")
  test.text("4")
  test.key("Return")
  test.match(state().shown, 9, "Shift+Tab goes back to the field before")
  -- a press elsewhere, as on the board beside the blocks, gives what a field typed to onSubmit too
  test.click(at("two:value", 0.5, 0.5))
  test.click(at("two:value", 0.5, 0.5))
  test.key("Ctrl+A")
  test.text("1")
  test.click(onBoard(900, 600))
  test.match(state().shown, 5, "a press elsewhere submits a field")

  -- the middle button moves the view
  local before = state().rects.one
  x, y = onBoard(600, 400)
  test.press(x, y, 2)
  test.move(x + 30, y + 20)
  test.release(x + 30, y + 20, 2)
  local after = state().rects.one
  test.match({ math.floor(after.x - before.x + 0.5), math.floor(after.y - before.y + 0.5) }, { 30, 20 }, "the middle button moves the view")

  -- Fit shows every block whole
  test.click(at("fit"))
  board = state().rects.board

  for _, id in ipairs({ "one", "two", "add", "show" }) do
    local rect = state().rects[id]
    test.match(rect.x >= board.x and rect.y >= board.y and rect.x + rect.width <= board.x + board.width and rect.y + rect.height <= board.y + board.height, true,
      id .. " shows whole after Fit")
  end

  -- zoomed out, a wire stays a line of whole pixels along all its length, as it does not thin below a pixel and break where a nearly
  -- level wire's thin strip misses the pixels' middles
  x, y = onBoard(600, 400)
  for _ = 1, 10 do
    test.wheel(x, y, -1)
  end
  local x1, y1 = at("add.sum")
  local x2, y2 = at("show.value")
  local top, bottom = math.floor(math.min(y1, y2)) - 3, math.ceil(math.max(y1, y2)) + 3
  local broken = {}
  for column = math.ceil(x1) + 4, math.floor(x2) - 4, 2 do
    local above, below, drawn = test.pixel(column, top - 6), test.pixel(column, bottom + 6), false
    for row = top, bottom do
      local p = test.pixel(column, row)
      drawn = drawn or (p ~= above and p ~= below)
    end
    if not drawn then
      broken[#broken + 1] = column
    end
  end
  test.match({ x2 - x1 > 20, broken }, { true, {} }, "a zoomed out wire is whole")

  -- at each zoom, a block's text is drawn inside the width that it was laid out with, as a font's letters do not scale evenly with its
  -- size, and the core draws it at a whole size: the strip just right of the show's text, a long number, is the block's own colour, as
  -- the padding left of it is, from a zoom of about a half, whose padding is wider than the strip
  for _ = 1, 4 do
    test.wheel(x, y, 1)
  end
  test.click(at("two:value", 0.5, 0.5))
  test.click(at("two:value", 0.5, 0.5))
  test.key("Ctrl+A")
  test.text("1234567.25")
  test.key("Return")
  local over = {}
  for step = 1, 5 do
    local rect = state().rects["show:shown"]
    local left, right = panel.x + rect.x, panel.x + rect.x + rect.width
    local plain = test.pixel(math.floor(left) - 2, math.floor(panel.y + rect.y + rect.height / 2))
    for row = math.ceil(panel.y + rect.y), math.floor(panel.y + rect.y + rect.height) - 1 do
      for column = math.floor(right) + 1, math.floor(right) + 3 do
        if test.pixel(column, row) ~= plain and over[#over] ~= step then
          over[#over + 1] = step
        end
      end
    end
    test.wheel(x, y, 1)
  end
  test.match(over, {}, "a zoomed text stays inside its width")

  -- the eye at the show's title's end hides its picture, and shows it again: the block keeps the image meanwhile, which ui let go
  local shown = test.pixel(at("show:picture", 0.5, 0.5))
  test.click(at("show:eye"))
  test.wait()
  test.match(state().rects["show:picture"], nil, "the eye hides the picture")
  -- ui keeps what the last two shows drew
  test.move(at("board", 0.5, 0.97))
  test.wait()
  collectgarbage()
  test.click(at("show:eye"))
  test.wait()
  test.match(test.pixel(at("show:picture", 0.5, 0.5)), shown, "the eye shows the picture again")

  -- a right click beside the blocks opens the board's menu; typing names what its named entry makes, which the search's list shows after
  -- what the search found, with the name after its label, so Return takes the closest entry, and the named one when the search found
  -- nothing else (OpenECS DESIGN 6.8)
  local mx, my = at("board", 0.5, 0.97)
  test.click(mx, my, 3)
  test.text("number")
  local entries = test.menu()
  test.match(entries[1].chosen and entries[1].label ~= "Add a number named", true, "what the search found comes first")
  test.match(entries[#entries], { label = "Add a number named", place = "\u{201C}number\u{201D}" }, "the named entry comes after it")
  -- Escape clears the search, and keeps the menu
  test.key("Escape")
  test.text("speed")
  test.match(test.menu()[1], { label = "Add a number named", place = "\u{201C}speed\u{201D}", chosen = true },
    "the named entry is chosen when the search finds nothing else")
  test.key("Return")
  test.match(state().places.speed ~= nil, true, "the named entry makes a block of the typed name")

  -- chosen with nothing typed, it runs with an empty search, never with none, so the block is named by its kind and number
  local function numbered()
    local count = 0

    for id in pairs(state().places) do
      count += id:match("^number%d+$") and 1 or 0
    end

    return count
  end

  local before = numbered()
  mx, my = at("board", 0.2, 0.97)
  test.click(mx, my, 3)
  test.choose("Add a number named")
  test.match(numbered(), before + 1, "the named entry with nothing typed")
  test.match(state().places[""], nil, "a block without a name")
end
