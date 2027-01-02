-- the checks of the controls, which the Lua plugin and the C plugin pass alike: each control changes the panel's state, clicks on the button count, and clicks
-- beside it do not; number is the panel's and its workspace's number, and title the panel's title before the clicks are counted in it

return function(test, number, title)
  local panel = test.rect(number)

  -- what the session keeps of the panel: once a section that ui keeps is closed, ui's part, as the panel saves nothing of its own; and what a
  -- test reads of it, its testState, and the middle of an element in the window
  local function saved()
    return test.session().workspaces[number].windows[1].panels[1].state or {}
  end

  local function state()
    return test.panel(number).test
  end

  test.match({ saved().rects, saved().own }, { nil, nil }, "the session keeps nothing of what a test reads")

  local function at(id, across, down)
    local rect = state().rects[id]
    return panel.x + rect.x + rect.width * (across or 0.5), panel.y + rect.y + rect.height * (down or 0.5)
  end

  -- the panel looks the same on pixels and on the GPU: the colours inside its elements, away from their text and edges
  test.match({
    view = test.pixel(panel.x + 5, panel.y + 5),
    button = test.pixel(at("button", 0.04)),
    field = test.pixel(at("name", 0.97)),
    list = test.pixel(at("list", 0.5, 0.97)),
  }, { view = "#303030", button = "#4A4A4A", field = "#1E1E1E", list = "#303030" }, "the colours inside the elements")

  -- the tint's swatch, an image made in memory: two pixels by one fit its square box's width, so the middle of the box is the tint, and its top
  -- is the panel's colour
  local function swatch(name)
    test.match({ test.pixel(at("swatch", 0.5, 0.5)), test.pixel(at("swatch", 0.5, 0.05)) }, { state().tint:upper(), "#303030" }, name)
  end

  -- whether the heading of the colours shows it too, a line high beside its title
  local function inHeading(color)
    for part = 0, 1, 0.01 do
      if test.pixel(at("colors:heading", part, 0.5)) == color then
        return true
      end
    end

    return false
  end

  swatch("the swatch of the first tint")

  -- the pointer has the shape that the element under it gives it, and the system's arrow elsewhere
  test.move(at("swatchReset"))
  test.match(state().cursor, "pointer", "the pointer over the swatch")
  test.move(at("button"))
  test.match(state().cursor, "default", "the pointer over the button")

  -- the title and the notes grow with the user's font size, by the textScale of their styles, so they keep their size beside the text
  local usual = state()
  test.setSetting("ecs.fontSize", 20)
  local grown = state()
  test.setSetting("ecs.fontSize", nil)
  test.match({ usual.textSizes, grown.textSizes }, { { text = 13, title = 18, note = 12 }, { text = 20, title = 28, note = 18 } }, "the sizes of the texts")
  local titleGrew, noteGrew = grown.rects.title.height / usual.rects.title.height, grown.rects.beside.height / usual.rects.beside.height
  test.match({ math.abs(titleGrew - 28 / 18) < 0.1, noteGrew > 1.4 }, { true, true }, "a title and a note that grew with the text")
  test.match(state().rects, usual.rects, "the sizes at the usual font size again")

  test.click(at("button"))
  test.click(at("button"))
  test.click(panel.x + 5, panel.y + 5)
  test.match(test.panel(number), { title = title .. " (2)" })

  -- a clickable row's click gets how many quick presses in a row made it: a test counts them on its own clock, which only test.wait moves on,
  -- so a computer slow between two clicks still makes them a double click, and a wait longer than the system's double click time does not
  test.click(at("twice"))
  test.click(at("twice"))
  test.match(state().doubled, 1, "a double click on a clickable row")
  test.wait(0.6)
  test.click(at("twice"))
  test.match(state().doubled, 1, "a click after a wait is a first one")
  local started = os.clock()
  while os.clock() - started < 0.6 do
  end
  test.click(at("twice"))
  test.match(state().doubled, 2, "a slow computer between two clicks makes them a double click")

  -- the button's tooltip shows in a popup when the pointer rests on it, and goes when the pointer leaves
  test.move(at("button"))
  test.wait(0.8)
  test.match(state().tip, "button", "the tooltip")
  test.match((pcall(test.popup, 1)), true, "the tooltip's popup")
  test.move(panel.x + 5, panel.y + 5)
  test.match(state().tip, nil, "the tooltip gone")
  test.match((pcall(test.popup, 1)), false, "the tooltip's popup closed")

  -- the pointer goes through a tooltip, so a click on the button counts while its tooltip shows, and hides the tooltip
  test.move(at("button"))
  test.wait(0.8)
  test.click(at("button"))
  test.match(state().clicks, 3, "a click while the tooltip shows")
  test.match(state().tip, nil, "the tooltip gone at a click")

  -- a click on the first tab gives the tabs the keys, and Right and Left choose the next and the one before
  test.click(at("tab", 0.02))
  test.key("Right")
  test.match(state().tab, "About", "the second tab")
  test.key("Left")
  test.match(state().tab, "Options", "the first tab")

  -- the wheel over the tabs chooses the next one, down or right, a step at a time, and stops at the ends; a touchpad's parts add up to a step
  local tabX, tabY = at("tab", 0.02)
  local turned = {}

  for i, turn in ipairs({ -1, -0.5, -0.5, -3, 1, 1, 1 }) do
    test.wheel(tabX, tabY, turn)
    turned[i] = state().tab
  end

  test.match(turned, { "About", "About", "Table", "Table", "About", "Options", "Options" }, "the tabs that the wheel chose")
  test.wheel(tabX, tabY, -1, "Shift")
  test.match(state().tab, "About", "the tab that Shift and the wheel chose")
  test.wheel(tabX, tabY, 1)

  -- the panel's own event gets only the keys that ui did not take: the tabs took Right and Left, and no element takes x
  test.match(state().untaken, 0, "the keys that ui took")
  test.key("x")
  test.match(state().untaken, 1, "a key that ui did not take")

  -- a toggle's box, off, lights while it is pressed, as a clickable row does (OpenECS-std DESIGN 5); a release away from it changes nothing
  local idle = test.pixel(at("sound", 0.03))
  test.press(at("sound", 0.03))
  local pressed = test.pixel(at("sound", 0.03))
  test.release(panel.x + 2, panel.y + panel.height - 2)
  test.match({ pressed ~= idle, state().sound }, { true, false }, "the toggle's box while it is pressed")

  -- one toggle of the two, of which one is on: a dash in its box, and a switch's knob in the middle. A click turns both on, and the next both off
  local function looks()
    local colors = {}
    for _, id in ipairs({ "both", "bothSwitch" }) do
      -- along the middle, which the dash fills and the check mark crosses, so they differ at any place of the box between two pixels
      for tenth = 1, 9 do
        colors[#colors + 1] = test.pixel(at(id, tenth / 10))
      end
    end
    return { box = table.concat(colors, " ", 1, 9), switch = table.concat(colors, " ", 10, 18) }
  end
  local mixed = looks()
  test.match({ state().sound, state().dark }, { false, true }, "one of the two is on")
  test.click(at("both"))
  test.match({ state().sound, state().dark }, { true, true }, "a click on a mixed toggle turns both on")
  test.move(panel.x + 2, panel.y + 2)
  local on = looks()
  test.click(at("bothSwitch"))
  test.match({ state().sound, state().dark }, { false, false }, "the next click turns both off")
  test.move(panel.x + 2, panel.y + 2)
  local off = looks()
  test.match({ mixed.box ~= on.box, mixed.box ~= off.box, on.box ~= off.box, mixed.switch ~= on.switch, mixed.switch ~= off.switch, on.switch ~= off.switch },
    { true, true, true, true, true, true }, "a toggle that is mixed, on and off look apart")
  test.click(at("dark", 0.05))
  test.move(panel.x + 2, panel.y + 2)
  test.match({ state().dark, looks() }, { true, mixed }, "one of the two on again, which shows a dash again")

  test.click(at("sound", 0.05))
  test.match(state().sound, true, "the toggle")

  -- the knob is dragged from the middle to the right end
  local x, y = at("volume")
  local right = at("volume", 1)
  test.drag(x, y, right + 20, y)
  test.match(state().volume, 1.0, "the slider")
  test.match(state().kept, 1.0, "the slider's release")

  -- while the left button drags the knob, a click of the middle button leaves the drag to the left one: the knob follows the pointer out of the
  -- panel, and only the left button's release ends the drag
  test.press(x, y)
  test.click(x, y, 2)
  test.move(panel.x - 20, y)
  test.match(state().kept, 1.0, "the slider kept while its drag goes on")
  test.match(state().volumeDragging, true, "the slider's drag tells onChange it is one")
  test.release(panel.x - 20, y)
  test.match({ state().volume, state().kept }, { 0.0, 0.0 }, "the slider dragged while another button is clicked")
  -- the slider has the keys after its drag: Right gives the next value, and onChange hears it is no drag
  test.key("Right")
  test.match({ state().volume, state().volumeDragging }, { 0.1, false }, "Right on the slider is no drag")
  -- Escape during a drag ends it: onCancel runs, and the volume is the one that the drag started from
  test.press(x, y)
  test.move(right, y)
  test.key("Escape")
  test.release(right, y)
  test.match({ state().volume, state().kept, state().cancelled }, { 0.1, 0.1, "volume" }, "Escape puts the slider back")

  test.click(at("size", 5 / 6))
  test.match(state().size, "L", "the selector")
  -- a choice of the selector lights under the pointer, and takes the accent while it is pressed, as a button does
  local cx, cy = at("size", 1 / 6, 0.15)
  local before = test.pixel(cx, cy)
  test.move(cx, cy)
  local over = test.pixel(cx, cy)
  test.press(cx, cy)
  local held = test.pixel(cx, cy)
  test.release(panel.x + 2, panel.y + panel.height - 2)
  test.match({ over ~= before, held ~= over, state().size }, { true, true, "L" }, "a choice of the selector under the pointer and pressed")

  -- the dropdown opens its choices in a popup, one row each
  test.click(at("fruit"))
  local menu = test.popup(1)
  test.click(menu.x + 10, menu.y + menu.height * 2.5 / 3)
  test.match({ state().fruit, state().fruitChanges }, { "Cherry", 1 }, "the dropdown")
  -- onChange runs only for another value, and a macro in C gives only that: choosing the chosen fruit again changes nothing
  test.click(at("fruit"))
  menu = test.popup(1)
  test.click(menu.x + 10, menu.y + menu.height * 2.5 / 3)
  test.match({ state().fruit, state().fruitChanges }, { "Cherry", 1 }, "the chosen fruit chosen again")
  -- typing in it shows only the choices that hold the text, and Return chooses the first of them
  test.click(at("fruit"))
  test.key("A")
  test.key("N")
  test.key("Return")
  test.match(state().fruit, "Banana", "the dropdown's search")
  -- a search that matches nothing says so, on a row below what is typed, and Escape closes the popup
  test.click(at("fruit"))
  test.key("Z")
  test.match(test.popup(1).height > state().rects.fruit.height * 1.5, true, "a search that matches nothing says so")
  test.key("Escape")
  test.key("Escape")

  -- the Find button opens a popup of ui's elements below it: its field has the keys at once, so typing filters the fruits, and Return
  -- chooses the first; a click on a row chooses its fruit, and both close the popup. A panel in C takes a click or Return at its next draw,
  -- which opens or closes the popup, so the test waits for a frame
  test.click(at("find"))
  test.wait(0.05)
  local finder = test.popup(1)
  local find = state().rects.find
  test.match({ finder.y >= panel.y + find.y + find.height - 1, state().finding }, { true, "" }, "the finder below the Find button")
  test.text("rr")
  test.match(state().finding, "rr", "the finder's field takes typing")
  test.key("Return")
  test.wait(0.05)
  test.match({ fruit = state().fruit, finding = state().finding or false, open = (pcall(test.popup, 1)) }, { fruit = "Cherry", finding = false, open = false }, "Return chooses the first fruit found")
  -- the list of matches chooses nothing, so its rows are to the keys what a scroll element holds: Tab goes from the field to the first, then to
  -- the second, and Return on a row does what a click on it does
  test.click(at("find"))
  test.wait(0.05)
  test.key("Tab")
  test.key("Tab")
  test.key("Return")
  test.wait(0.05)
  test.match({ state().fruit, state().finding or false }, { "Banana", false }, "Tab reaches a row of a list that chooses nothing")
  test.click(at("find"))
  test.wait(0.05)
  test.text("a")
  finder = test.popup(1)
  -- the finder's look is its own: the colour selected below its rows and at its edge, where ui's frame would be
  local selected = test.setting("ecs.colorSelected"):sub(1, 7)
  test.match({ test.pixel(finder.x + finder.width / 2, finder.y + finder.height - 3), test.pixel(finder.x + 0.5, finder.y + finder.height / 2) },
    { selected, selected }, "the finder's background, and no border")
  local second = state().secondMatch
  test.click(finder.x + second.x + second.width / 2, finder.y + second.y + second.height / 2)
  test.wait(0.05)
  test.match({ state().fruit, (pcall(test.popup, 1)) }, { "Banana", false }, "a click on the second fruit found")
  -- an element in a popup shows its tooltip, as a panel's does, through the core; a fruit dragged out of the finder and dropped on the Fruit
  -- dropdown chooses it, and the finder stays open
  test.click(at("find"))
  test.wait(0.05)
  test.text("e")
  finder = test.popup(1)
  second = state().secondMatch
  local secondX, secondY = finder.x + second.x + second.width / 2, finder.y + second.y + second.height / 2
  test.move(secondX, secondY)
  test.wait(1)
  test.match(test.tooltip(), { text = "Drag it onto Fruit to choose it" }, "the tooltip of a row in the finder")
  -- a right click during the drag does nothing: the fruit stays held, and drops with the left button
  local fruitX, fruitY = at("fruit")
  test.press(secondX, secondY)
  test.move((secondX + fruitX) / 2, (secondY + fruitY) / 2)
  test.move(fruitX, fruitY)
  test.click(fruitX, fruitY, 3)
  test.match(state().fruit, "Banana", "a right click does not drop the fruit held over the dropdown")
  test.release(fruitX, fruitY)
  test.wait(0.05)
  test.match({ state().fruit, state().finding }, { "Cherry", "e" }, "a fruit dragged from the finder onto the dropdown")
  test.key("Escape")
  test.click(at("find"))
  test.wait(0.05)
  test.key("Escape")
  test.match({ state().fruit, state().finding or false }, { "Cherry", false }, "Escape closes the finder")

  -- a dropdown of more choices than the window holds shows no more than its room, inside the window, and scrolls as every list does: a
  -- wheel step moves it ui.wheelStep on, so the row at its top is the choice there; Down past the last row shown scrolls too
  local box = panel
  test.click(at("item"))
  local long = test.popup(1)
  local row = long.height / math.floor(long.height / (menu.height / 3) + 0.5)
  -- the window's edge is the frame's width below the panel, as it is left of it
  test.match({ long.y >= 0, long.y + long.height <= box.y + box.height + box.x, long.height < 40 * row }, { true, true, true },
    "the long dropdown keeps inside the window")
  test.wheel(long.x + 10, long.y + 10, -1)
  test.click(long.x + 10, long.y + row / 2)
  test.match(state().item, "Item " .. math.floor((test.setting("ui.wheelStep") + row / 2) / row) + 1, "the wheel scrolls the long dropdown")

  -- a dropdown with folders opens the core's menu below it, a submenu for each folder: Right opens Fruit, and Cherry is chosen
  test.click(at("snack"))
  test.match({ test.menu()[1], test.menu()[2] }, { { label = "Fruit", chosen = true }, { label = "Nut" } }, "the snack's folders")
  test.key("Right")
  test.choose("Cherry")
  test.match(state().snack, "Fruit/Cherry", "a snack chosen in a folder")
  -- a dropdown with onOpen opens the plugin's own menu below it, whose New basket is named by the menu's search; Return on it opens it too
  test.click(at("basket"))
  test.match({ test.menu()[1], test.menu()[2] }, { { label = "New basket" }, { label = "Small" } }, "the basket's own menu")
  test.text("Large")
  test.key("Return")
  test.match(state().basket, "Large", "a new basket, named by the search")
  test.key("Return")
  test.choose("Small")
  test.match(state().basket, "Small", "Return opens the dropdown's menu again")
  test.click(at("item"))
  for _ = 1, 40 do
    test.key("Down")
  end
  test.key("Return")
  test.match({ state().item, state().itemNumber }, { "Item 1", 41 }, "Down scrolls to the last choice, which shows the same as the first")

  -- the number field keeps its number from 0 to 10; Up and Down change it by 1, a text that is not a number is not taken, and a sum is
  test.click(at("count"))
  test.text("7")
  test.match(state().countDragging, false, "a typed number is no drag")
  test.key("Return")
  test.match(state().count, 10, "the number, kept to its maximum")
  test.click(at("count"))
  test.key("Down")
  test.match(state().count, 9, "the number, one step down")
  test.text("x")
  test.key("Return")
  test.key("Escape")
  test.match(state().count, 9, "the number, after a text that is not one")
  -- a sum gives its result
  test.click(at("count"))
  test.key("Ctrl+A")
  test.text("2*3+1")
  test.key("Return")
  test.match(state().count, 7, "the number, from a sum")

  -- over the number, and while it drags, the pointer shows two arrows across, as over a divider between side-by-side panels
  local x, y = at("count")
  test.move(x, y)
  test.match(state().cursor, "resizeX", "the pointer over the number")
  test.move(at("button"))
  test.match(state().cursor, "default", "the pointer off the number")

  -- an element under the pointer lights up, and no longer once the pointer has left the panel
  test.move(x, y)
  local unlit = test.pixel(at("button", 0.02, 0.5))
  test.move(at("button"))
  local lit = test.pixel(at("button", 0.02, 0.5))
  test.move(300, 10)
  test.match({ lit ~= unlit, test.pixel(at("button", 0.02, 0.5)) }, { true, unlit }, "the button once the pointer has left the panel")

  -- a drag sideways on the number changes it by a step each unit, kept from 0 to 10, and a tenth of that with Shift
  test.press(x, y)
  test.move(x - 20, y)
  test.match(state().countDragging, true, "a drag sideways tells onChange it is one")
  test.match(state().cursor, "resizeX", "the pointer while the number drags")
  test.release(x - 20, y)
  test.drag(x, y, x - 40, y)
  test.match(state().count, 0, "a drag to the left, down to the least")
  test.drag(x, y, x + 100, y)
  test.match(state().count, 10, "a drag to the right, up to the most")
  test.drag(x, y, x - 20, y, "Shift")
  test.match(state().count, 8, "a drag with Shift, by a tenth of the steps")
  -- Escape during a drag ends it where it started, and the release gives nothing
  test.press(x, y)
  test.move(x + 30, y)
  test.key("Escape")
  test.release(x + 30, y)
  test.match(state().count, 8, "Escape puts the number back")
  -- a move past a limit counts for nothing, so the way back changes the number at once
  local scale = test.setting("ecs.scale")
  test.press(x, y)
  test.move(x + 500, y)
  test.move(x + 500 - 5 * scale, y)
  test.release(x + 500 - 5 * scale, y)
  test.match(state().count, 5, "a drag back from the limit")
  test.drag(x, y, x + 30 * scale, y, "Shift")
  test.match(state().count, 8, "the number as it was")
  -- the pointer is held while a number drags, so the drag goes on past the window's edge, and the field shows each number that it gives, also
  -- where the panel takes the number at the release only, as the panel in Lua does this one
  local ratioX, ratioY = at("ratio")
  local function look()
    local colors = {}
    for i = 1, 40 do
      colors[i] = test.pixel(at("ratio", i / 41, 0.5))
    end
    return table.concat(colors)
  end
  local before, ratio = look(), state().ratio
  test.press(ratioX, ratioY)
  test.move(ratioX + 4000, ratioY)
  test.match(look() ~= before, true, "the field shows the number that the drag gives")
  test.move(ratioX + 5000, ratioY)
  test.release(ratioX + 5000, ratioY)
  test.match(math.abs(state().ratio - ratio - 5000 / scale) < 0.001, true, "a drag past the window's edge")
  test.press(ratioX, ratioY)
  test.move(ratioX - 5000, ratioY)
  test.release(ratioX - 5000, ratioY)
  test.match(math.abs(state().ratio - ratio) < 0.001, true, "a drag back past the window's other edge")

  -- the ratio, 2/3, shows 0.67 at the left of its field, as every field's text, with digits = 2: the right of the field has no text
  local function inked(id, from, to)
    local any = false
    for i = 0, 15 do
      for _, down in ipairs({ 0.35, 0.5, 0.65 }) do
        any = any or test.pixel(at(id, from + (to - from) * i / 15, down)) ~= "#1E1E1E"
      end
    end
    return any
  end
  test.match({ inked("ratio", 0.08, 0.45), inked("ratio", 0.55, 0.92) }, { true, false }, "the ratio's two digits at its left")

  -- the ratio is optional, so an emptied field takes it away, nil in Lua and a NAN in C, and a typed one gives it back; the count is not, and
  -- its emptied field goes on typing until Escape
  local function typed(id, text)
    test.click(at(id))
    test.key("Ctrl+A")
    if text == "" then
      test.key("Delete")
    else
      test.text(text)
    end
    test.key("Return")
  end
  typed("ratio", "")
  test.match(state().ratio == nil or state().ratio ~= state().ratio, true, "an emptied optional number")
  typed("ratio", "2/3")
  test.match(math.abs(state().ratio - 2 / 3) < 0.001, true, "the number typed again")
  -- a ratio below 0 is marked as wrong, with valid, and Return does not give it, so the field goes on typing
  test.click(at("ratio"))
  test.key("Ctrl+A")
  test.text("-1")
  test.wait()
  test.key("Return")
  test.key("Ctrl+A")
  test.text("2/3")
  test.key("Return")
  test.match(math.abs(state().ratio - 2 / 3) < 0.001, true, "a number that valid refused, and the one typed after it")
  local count = state().count
  typed("count", "")
  test.key("Escape")
  test.match(state().count, count, "a number that is not optional")

  -- a number of two that differ is empty: a drag has no number to start from, nor has Up, and Return leaves it as it is, while a typed one goes to both
  local places = { state().placeX, state().placeY }
  local emptyX, emptyY = at("bothPlaces")
  test.move(emptyX, emptyY)
  test.match({ inked("bothPlaces", 0.05, 0.95), state().cursor }, { false, "default" }, "a number without a value")
  test.drag(emptyX, emptyY, emptyX + 30, emptyY)
  test.key("Up")
  test.key("Return")
  test.match({ state().placeX, state().placeY }, places, "a drag, Up and Return on a number without a value")
  -- its field left empty by Return gives nothing, so onCancel tells that the edit is over
  test.click(emptyX, emptyY)
  test.key("Return")
  test.match({ state().placeX, state().placeY, state().cancelled }, { places[1], places[2], "bothPlaces" }, "Return in a number that stays empty")
  test.click(emptyX, emptyY)
  test.text("6*7")
  test.key("Return")
  test.match({ state().placeX, state().placeY }, { 42, 42 }, "a number typed for both")
  test.match(inked("bothPlaces", 0.02, 0.12), true, "the number of both")
  -- now that it has a number, a drag changes it; a number with onCancel gets that at Escape
  test.press(emptyX, emptyY)
  test.move(emptyX + 30, emptyY)
  test.key("Escape")
  test.release(emptyX + 30, emptyY)
  test.match({ state().placeX, state().placeY, state().cancelled }, { 42, 42, "bothPlaces" }, "Escape during the drag of the number of both")

  -- a slider without a value shows its bar alone, a press gives it one, and Escape during that drag gives none back
  local function bar()
    local colors = {}
    for i = 0, 20 do
      colors[#colors + 1] = test.pixel(at("bothSlide", 0.02 + 0.96 * i / 20))
    end
    return table.concat(colors)
  end
  local slid = bar()
  test.click(at("placeX"))
  test.key("Ctrl+A")
  test.text("7")
  test.key("Return")
  test.match({ state().placeX, state().placeY }, { 7, 42 }, "two numbers that differ again")
  local empty = bar()
  test.match(empty ~= slid, true, "the slider without its knob")
  local slideX, slideY = at("bothSlide")
  test.press(slideX, slideY)
  test.move(at("bothSlide", 0.9))
  test.match(bar() ~= empty, true, "the knob while the slider is dragged")
  test.key("Escape")
  test.release(at("bothSlide", 0.9))
  test.move(panel.x + 2, panel.y + 2)
  test.match({ state().placeX, state().placeY, bar() == empty }, { 7, 42, true }, "Escape gives the slider no value back")
  test.key("Right")
  test.match({ state().placeX, state().placeY }, { 7, 42 }, "Right on a slider without a value")
  test.click(slideX, slideY)
  test.match({ state().placeX, state().placeY }, { 0, 0 }, "a press on the middle of the slider, for both")

  -- a property's controls stand at its row's right edge, a child with slot = "end" last; the number's unit is at its field's right
  local rects = state().rects
  local row, reset, count = rects.countRow, rects.resetCount, rects.count
  test.match(math.abs(reset.x + reset.width - (row.x + row.width)) < 1, true, "a property's last child at the row's right edge")
  test.match(count.x > row.x + row.width / 3, true, "a property's controls at the row's right, after its label")
  test.match(row.y + row.height > count.y + count.height + 8, true, "a property's note under its row")
  test.click(at("resetCount"))
  test.match(state().count, 3, "a property's button in the end slot")


  -- the curve's lines divide its field into 7 columns across and 2 rows up, in place of 4 and 4: a line stands at 1/7 and 6/7 across and
  -- half way up, and none at a quarter, nor at three quarters up, away from the curve from bottom left to top right
  local fade, scale, inset = state().rects.fade, test.setting("ecs.scale") or 1, 5
  local function inField(across, up)
    local width, height = fade.width - 2 * inset * scale, fade.height - 2 * inset * scale
    return test.pixel(panel.x + fade.x + inset * scale + across * width + 0.5 * scale, panel.y + fade.y + inset * scale + (1 - up) * height + 0.5 * scale)
  end
  local fieldColor = inField(0.25, 0.85)
  test.match({ inField(1 / 7, 0.85) ~= fieldColor, inField(6 / 7, 0.15) ~= fieldColor, inField(0.9, 0.5) ~= fieldColor, inField(0.1, 0.75) },
    { true, true, true, fieldColor }, "the curve's lines in 7 columns and 2 rows")

  -- the curve: a press on its empty part adds a point there and drags it, and the release gives the points to onSubmit
  local fadeX, fadeY = at("fade", 0.5, 0.2)
  test.drag(fadeX, fadeY, fadeX, fadeY + 1)
  test.match({ #state().fade, state().fade[2].y > 0.6 }, { 3, true }, "a press on the curve's empty part adds a point")
  -- a drag moves the point, and Escape before the release puts the points back
  local _, low = at("fade", 0.5, 0.9)
  -- each press waits past the double click's time, as two quick presses on a point take it away
  test.wait(0.6)
  test.press(fadeX, fadeY + 1)
  test.move(fadeX, low)
  test.match(state().fadeDragging, true, "a drag of the curve's point tells onChange it is one")
  test.key("Escape")
  test.release(fadeX, low)
  test.match({ #state().fade, state().fade[2].y > 0.6 }, { 3, true }, "Escape puts the curve's point back")
  test.wait(0.6)
  test.drag(fadeX, fadeY + 1, fadeX, low)
  test.match(state().fade[2].y < 0.4, true, "a drag moves the curve's point")
  -- a double click on the point takes it away; the ends stay
  test.wait(0.6)
  test.click(fadeX, low)
  test.click(fadeX, low)
  test.match(#state().fade, 2, "a double click takes the curve's point away")
  test.wait(0.6)
  test.click(at("fade", 0.02, 0.9))
  test.click(at("fade", 0.02, 0.9))
  test.match(#state().fade, 2, "the curve keeps its ends")

  -- a right click on a curve's point chooses it and opens its menu: the way to the next point, its slope, and Delete on a point between the
  -- ends; each choice is one edit
  local function pointMenu(x, y, label)
    test.wait(0.6)
    test.click(x, y, 3)
    local labels = {}

    for _, entry in ipairs(test.menu() or {}) do
      if entry.label then
        labels[entry.label] = entry.keys or true
      end
    end

    if label then
      test.choose(label)
    else
      test.key("Escape")
    end

    return labels
  end

  test.wait(0.6)
  local midX, midY = at("fade", 0.5, 0.5)
  test.click(midX, midY)
  local labels = pointMenu(midX, midY, "Flat")
  test.match({ labels.Smooth, labels.Straight, labels.Steps, labels["Auto slope"], labels.Delete }, { "\u{2022}", true, true, "\u{2022}", true },
    "a curve's point's menu, with its blend and its automatic slope marked")
  test.match(state().fade[2].slope, 0, "Flat gives the curve's point slope 0")
  -- the chosen point's handle lies along its slope, 16 units each side, and a drag of its end gives the point the slope to the pointer;
  -- Escape during the drag puts the slope back
  local unit = state().rects.fade.height / 48
  local handleX, up = midX + 16 * unit, midY - 10 * unit
  test.wait(0.6)
  test.press(handleX, midY)
  test.move(handleX, up)
  test.match(state().fadeDragging, true, "a drag of the curve's handle tells onChange it is one")
  test.key("Escape")
  test.release(handleX, up)
  test.match(state().fade[2].slope, 0, "Escape puts the curve's slope back")
  test.wait(0.6)
  test.drag(handleX, midY, handleX, up)
  test.match(state().fade[2].slope > 0, true, "a drag of the curve's handle gives its point a slope")
  pointMenu(midX, midY, "Auto slope")
  test.match({ #state().fade, state().fade[2].slope == nil }, { 3, true }, "Auto slope takes the curve's point's slope away")
  pointMenu(midX, midY, "Steps")
  test.match(state().fade[2].blend, "steps", "Steps holds the curve's point's y to the next point")
  -- the last point, at the box's top right, inside its room of 5 units
  local fadeLeft, fadeTop = at("fade", 0, 0)
  labels = pointMenu(fadeLeft + state().rects.fade.width - 5 * unit, fadeTop + 5 * unit)
  test.match({ labels.Steps == nil, labels.Delete == nil, labels["Auto slope"] }, { true, true, "\u{2022}" }, "the last point's menu has no way and no Delete")
  pointMenu(midX, midY, "Delete")
  test.match(#state().fade, 2, "Delete takes the curve's point away")

  -- the gradient: its bar is dark at the left and light at the right; a press on the bar adds a stop there, in the colour the bar shows, and
  -- chooses it; a drag moves it; a drag down off the bar takes it away, while two stay, and Delete takes away none of the last two
  test.match({ test.pixel(at("ramp", 0.03, 0.2)) < "#404040", test.pixel(at("ramp", 0.97, 0.2)) > "#C0C0C0" }, { true, true }, "the gradient's bar")
  local rampX, rampY = at("ramp", 0.5, 0.2)
  test.click(rampX, rampY)
  local grey = tonumber(state().ramp[2].color:sub(2, 3), 16)
  test.match({ #state().ramp, state().rampChosen, grey > 0x60 and grey < 0xA0 }, { 3, 2, true }, "a press on the bar adds a stop in the grey it shows, and chooses it")
  local _, marker = at("ramp", 0.5, 0.85)
  local leftX = at("ramp", 0.25, 0.85)
  test.drag(rampX, marker, leftX, marker)
  test.match(math.abs(state().ramp[2].position - 0.25) < 0.05, true, "a drag moves the stop")
  test.press(leftX, marker)
  test.move(rampX, marker)
  test.key("Escape")
  test.release(rampX, marker)
  test.match({ math.abs(state().ramp[2].position - 0.25) < 0.05, state().cancelled }, { true, "ramp" }, "Escape puts the stop back")
  test.drag(leftX, marker, leftX, marker + 80)
  test.match({ #state().ramp, state().rampChosen }, { 2, 0 }, "a drag down off the bar takes the stop away")
  -- the first stop's marker, half a marker in from the bar's left, as the bar is inset so the end markers fit
  test.click(at("ramp", 5 / state().rects.ramp.width, 0.85))
  test.key("Delete")
  test.match({ #state().ramp, state().rampChosen }, { 2, 1 }, "the gradient keeps two stops")

  -- an empty swatch shows the button alone inside: its two halves, white and black under a colour, are alike
  test.match(test.pixel(at("noTint", 0.3)) == test.pixel(at("noTint", 0.7)), true, "an empty swatch")

  -- the colour element opens a picker in a popup; a press in its square gives the colour there, more saturated and brighter to the top right,
  -- and Return closes it
  test.click(at("tint"))
  local picker = test.popup(1)
  test.click(picker.x + picker.width * 0.75, picker.y + picker.height * 0.1)
  test.key("Return")
  test.match(#state().tint == 7 and state().tint ~= "#3366CC", true, "the picked colour")
  swatch("a new swatch for the picked colour")

  -- the picker works from the keys too: the arrows move saturation and value, and Shift with Up and Down the hue; each move gives the colour
  test.click(at("tint"))
  local picked = state().tint
  test.key("Left")
  test.match(state().tint ~= picked, true, "the colour that Left gives")
  picked = state().tint
  test.key("Shift+Down")
  test.match(state().tint ~= picked, true, "the colour that Shift+Down gives")
  test.key("Return")
  swatch("a new swatch for each colour")

  -- the picker's field takes a typed colour at Return, also short and without #; a press outside the picker closes it
  test.click(at("tint"))
  picker = test.popup(1)
  test.click(picker.x + picker.width / 2, picker.y + picker.height - 16)
  test.key("Ctrl+A")
  test.text("f80")
  test.key("Return")
  test.match(state().tint, "#FF8800", "a typed colour")
  test.click(panel.x + 5, panel.y + 5)
  swatch("a new swatch for the typed colour")
  test.match({ inHeading("#FF8800"), inHeading("#3366CC") }, { true, false }, "the new swatch in the heading of the colours")

  -- at the swatch's right, a field of the colour's code, as wide as the longest code, which a row's room does not change; a code typed
  -- there and Return set the colour, and another text keeps the field typing
  local code, empty = state().rects["tint:code"], state().rects["noTint:code"]
  test.match({ code.x >= state().rects.tint.x + state().rects.tint.width, code.width == empty.width, code.width < state().rects.name.width },
    { true, true, true }, "the code's field at the swatch's right, as wide as a code")
  -- in a property, a colour without grow fills the controls' part, as a field does: its swatch takes the room, and its code keeps its width
  test.match(state().rects.noTint.width > state().rects.tint.width * 2, true, "a colour in a property fills the controls' part")
  test.click(at("tint:code"))
  test.key("Ctrl+A")
  test.text("not a colour")
  test.key("Return")
  test.match(state().tint, "#FF8800", "a text that is not a colour changes nothing")
  test.key("Ctrl+A")
  test.text("#0080ff")
  test.key("Return")
  test.match(state().tint:upper(), "#0080FF", "a code typed beside the swatch")
  swatch("a new swatch for the code typed beside it")

  -- the button at the right of the picker's field takes the colour under the next click, here the gradient's grey, and Escape takes none; the
  -- picker shows again after
  local greyX, greyY = at("ramp", 0.75, 0.2)
  local under = test.pixel(greyX, greyY)
  test.click(at("tint"))
  picker = test.popup(1)
  test.click(picker.x + picker.width - 16, picker.y + picker.height - 16)
  test.move(greyX, greyY)
  test.key("Escape")
  test.match(state().tint:upper(), "#0080FF", "Escape picks nothing")
  test.click(picker.x + picker.width - 16, picker.y + picker.height - 16)
  test.click(greyX, greyY)
  test.match(state().tint, under, "the colour under the click")
  test.match(test.popup(1), picker, "the picker is still open")
  test.click(panel.x + 5, panel.y + 5)
  swatch("a new swatch for the colour picked from the screen")

  -- the swatch is a control in the core's grip zone at the panel's top edge: a press on it clicks it, as the core's grip shows only beside it
  test.wait(0.6)
  test.click(at("swatchReset", 0.5, 0.1))
  test.match(state().tint:upper(), "#3366CC", "a press on the swatch at the top edge clicks it, not the grip")
  swatch("the swatch of the first tint again")

  -- a click on the section's heading hides what is below it
  test.click(at("colors:heading"))
  test.match({ state().colors, state().rects.tint }, { false, nil }, "the closed section")

  -- the list has anchor = "start": at its start it names no item to keep in place, and scrolled down it names the one at its top
  test.match(state().anchored, nil, "the list at its start keeps no item in place")
  local listX, listY = at("list")
  test.wheel(listX, listY, -1)
  test.wait()
  test.wait()
  local anchored = state().anchored
  assert(type(anchored) == "string" and anchored:match("^item:%d+$") and anchored ~= "item:1", "scrolled down, the list keeps its top item in place: " .. tostring(anchored))
  test.wheel(listX, listY, 1)
  test.wait()
  test.wait()

  test.click(at("item:2"))
  test.match({ state().selected, state().listChanges }, { 2, 1 }, "the list")
  -- a press on the chosen item chooses it again, which is no change: UI_CHANGED in C, and a comparison in Lua's onSelect
  test.click(at("item:2"))
  test.match({ state().selected, state().listChanges }, { 2, 1 }, "the chosen item pressed again")

  -- the click gave the list the keys, so Down chooses the next item; a list is one stop of Tab, which leaves it and comes back to it
  test.key("Down")
  test.match(state().selected, 3, "the item below")
  test.key("Tab")
  test.key("Shift+Tab")
  test.key("Up")
  test.match(state().selected, 2, "the item above, after Tab and Shift+Tab")

  -- typing goes in at the cursor, which the arrows move
  test.click(at("name"))
  test.text("abc")
  test.key("Left")
  test.key("Left")
  test.text("X")
  test.key("Home")
  test.key("Delete")
  test.match(state().name, "Xbc", "the field")

  -- Shift with a move selects, and typing replaces the selection; Ctrl moves by words
  test.key("Shift+End")
  test.text("Y")
  test.match(state().name, "Y", "the selection replaced")
  test.text("ab cd")
  test.key("Ctrl+Left")
  test.key("Ctrl+Shift+Right")
  test.key("Ctrl+X")
  test.match(state().name, "Yab ", "the word cut")
  test.key("Home")
  test.key("Ctrl+V")
  test.match(state().name, "cdYab ", "the word pasted")

  -- Ctrl+A selects all, and Backspace deletes the selection
  test.key("Ctrl+A")
  test.key("Backspace")
  test.match(state().name, "", "the field emptied")

  -- a font has no tab, and would draw a box for one: two spaces stand for it, on pixels and on the GPU, so the letter after it stands after them
  test.text("\tx")
  local unit = (test.setting("ecs.scale") or 1) / state().rects.name.width
  local space = 0.6 * test.setting("ecs.fontSize") -- how wide each letter of the core's font is
  local textStart = test.setting("ui.paddingX")
  test.match({
    inked("name", (textStart + 1) * unit, (textStart + 2 * space - 1) * unit),
    inked("name", (textStart + 2 * space) * unit, (textStart + 3 * space - 1) * unit),
  }, { false, true }, "a tab draws as two spaces")
  test.key("Ctrl+A")
  test.key("Backspace")

  -- a drag across the field selects what it passes over
  test.text("drag")
  local fromX, fromY = at("name", 0)
  fromX = fromX + 4 -- before the first letter, however wide the field is
  local toX = at("name", 0.99)
  test.drag(fromX, fromY, toX, fromY)
  test.text("Z")
  test.match(state().name, "Z", "the dragged selection replaced")
  -- Return submits the field: onSubmit in Lua, UI_SUBMITTED in C
  test.match(state().submitted, nil, "nothing submitted while typing")
  test.key("Return")
  test.match(state().submitted, "Z", "the field submitted with Return")

  -- a secret field takes what is typed, shows a dot for each character, and copies nothing: Ctrl+V in the name pastes what was copied
  -- before, not the secret
  test.click(at("password"))
  test.text("pässword")
  test.match(state().password, "pässword", "the secret field takes the text")
  test.key("Ctrl+A")
  test.key("Ctrl+C")
  test.key("Ctrl+X")
  test.match(state().password, "pässword", "Ctrl+X cuts nothing from a secret")
  test.click(at("name"))
  test.key("End")
  test.key("Ctrl+V")
  test.match(state().name, "Zcd", "Ctrl+C copied nothing from a secret")
  -- a disabled field takes no click and no typing
  test.click(at("code"))
  test.text("42")
  test.match(state().code, "", "a disabled field takes no typing")
  test.click(at("password"))

  -- the note wraps into more than one line
  test.match(state().rects.note.height > state().rects.name.height, true, "the wrapped text")

  -- Escape stops typing; the secret field is the last control that Tab stops at, as the disabled field after it takes no stop, so Tab
  -- goes round to the first, the swatch, and then to the button, which Space presses
  test.key("Escape")
  test.key("Tab")
  test.key("Tab")
  test.key("Space")
  test.match(state().clicks, 4, "the keys")

  -- a path is typed as a field is, and Return gives it; its button would open the file dialog
  test.click(at("file", 0.1))
  test.text("plugin.lua")
  test.key("Return")
  test.match(state().file, "plugin.lua", "the path")

  -- the About tab holds a tree; a click on a node's arrow opens it, and a click beside the arrow chooses the node
  test.click(at("tab", 0.02))
  test.key("Right")
  test.match(state().tab, "About", "the tab of the tree")

  -- the About tab's text ends with a link, which a click gives to the panel
  test.click(at("about", 0.95))
  test.match(state().link, "https://github.com/omerfuyar/OpenECS-std/blob/dev/docs/design/01-draw-and-ui.md#5-ui", "the clicked link")
  -- the tags' row wraps in its narrow column: the first two share a line, and the last is on a line below
  local tags = state().rects
  test.match({ tags["tag:2"].y == tags["tag:1"].y, tags["tag:6"].y > tags["tag:1"].y }, { true, true }, "the wrapped row")
  -- a text with maxLines = 2 takes two lines, as a text of two lines does, however long it is; the last ends with an ellipsis, which makes
  -- it wider than the same lines without one
  local lines = state().rects.lines
  test.match({ tags.cut.height, tags.cutLines.height, tags.cutSpans.height }, { lines.height, lines.height, lines.height }, "the texts cut to two lines")
  test.match({ tags.cutLines.width > lines.width, tags.cutSpans.width > lines.width }, { true, true }, "the ellipsis of the cut texts")

  -- a field of several lines is as tall as its lines, up to its maxLines, 3; Shift+Return starts a line, and what stands beside it stays at
  -- the first
  local heights, beside = {}, {}
  test.click(at("remark"))
  for i, word in ipairs({ "One", "Two", "Three", "Four" }) do
    test.key(i > 1 and "Shift+Return" or "Home")
    test.text(word)
    heights[i], beside[i] = state().rects.remark.height, state().rects.remarkClear.y - state().rects.remark.y
  end
  test.match(state().remark, "One\nTwo\nThree\nFour", "the lines typed")
  local height = heights[2] - heights[1]
  test.match({ height > 10, math.abs(heights[1] - state().rects.name.height) < 0.01, math.abs(heights[3] - heights[2] - height) < 0.01, math.abs(heights[4] - heights[3]) < 0.01 },
    { true, true, true, true }, "a field as tall as its lines, and as three at most")
  test.match({ math.abs(beside[1]) < 0.01, math.abs(beside[4]) < 0.01 }, { true, true }, "the button beside the field's first line")

  -- Up and Down go through the lines, and keep the place across them where they began, here after four letters; Home and End go to a line's
  -- ends, and with Ctrl to the text's
  for _, key in ipairs({ "Up", "Up", "Up", "Down", "Down" }) do
    test.key(key)
  end
  test.text("-")
  test.key("Home")
  test.text(">")
  test.key("Ctrl+Home")
  test.text("0")
  test.key("Ctrl+End")
  test.text("!")
  local typed = "0One\nTwo\n>Thre-e\nFour!"
  test.match(state().remark, typed, "the keys that go through the lines")

  -- a selection goes over lines, and they are pasted as they were cut; a field of one line joins them by spaces
  local name = state().name
  test.key("Ctrl+Shift+Home")
  test.key("Ctrl+X")
  test.match(state().remark, "", "the lines cut")
  test.key("Ctrl+V")
  test.match(state().remark, typed, "the lines pasted")
  test.click(at("name"))
  test.key("Ctrl+A")
  test.key("Ctrl+V")
  test.match(state().name, "0One Two >Thre-e Four!", "the lines joined in a field of one line")
  test.key("Ctrl+A")
  test.text(name)

  -- while it is edited, the wheel scrolls its lines, down to the last here, so the second is at its top, where a click puts the cursor; and
  -- the scroll element around it stays
  test.click(at("remark", 0.5, 0.2))
  local top = state().rects.remark.y
  local x, y = at("remark", 0.8, 0.2)
  test.wheel(x, y, -9)
  test.click(x, y)
  test.text("2")
  test.match({ state().remark, state().rects.remark.y }, { (typed:gsub("Two", "Two2")), top }, "the field scrolled by the wheel")
  -- Return ends the typing, and the field shows its first lines again, and lets the wheel pass to the scroll element around it
  test.key("Return")
  test.text("lost")
  test.click(x, y)
  test.text("1")
  typed = typed:gsub("Two", "Two2"):gsub("One", "One1")
  test.match(state().remark, typed, "the first line at the top of a field that was not edited")
  test.key("Return")
  test.wheel(x, y, -9)
  test.match(state().rects.remark.y < top, true, "a field that is not edited lets the wheel pass")

  -- the tooltip of a field of several lines says how to start one, after the field's own text
  test.wheel(x, y, 9)
  for id, said in pairs({ remark = "What to remember\nShift+Enter starts a new line", story = "Shift+Enter starts a new line" }) do
    test.move(at(id, 0.5, 0.2))
    test.wait(0.8)
    test.match(test.tooltip(), { text = said }, "the tooltip of the field " .. id)
  end
  test.wheel(x, y, -9)

  -- the scroll element keeps the cursor in view in a field taller than it: at the field's last line, and then at its first
  local view = state().rects.remarks
  test.click(at("story"))
  for i = 1, 6 do
    test.key(i > 1 and "Shift+Return" or "Home")
    test.text("Line " .. i)
  end
  local story = state().rects.story
  test.match({ story.height > view.height, story.y < view.y, math.abs(story.y + story.height - view.y - view.height) < 1 }, { true, true, true }, "the last line in view")
  test.key("PageUp")
  test.key("Ctrl+Home")
  test.match(math.abs(state().rects.story.y - view.y) < 1, true, "the first line in view")
  test.key("Escape")

  -- a scroll element that scrolls sideways: its hours are as wide as they need, and it has a bar for each way, which take their room from it
  local plan, first, last = state().rects.plan, state().rects["hour:1:1"], state().rects["hour:1:12"]
  test.match({ last.x > plan.x + plan.width, state().rects["hour:4:1"].y + 10 > plan.y + plan.height }, { true, true }, "hours past the right and below")

  -- how far its first hour moved left and up since the start
  local function moved()
    local now = state().rects["hour:1:1"]
    return { left = first.x - now.x, up = first.y - now.y }
  end

  -- the wheel alone scrolls it down, and with Shift across; the hours that come into view are clicked where they show
  local planX, planY = at("plan", 0.5, 0.3)
  test.wheel(planX, planY, -1)
  local down = moved()
  test.match({ down.left, down.up > 0 }, { 0, true }, "the wheel scrolls the plan down")
  test.wheel(planX, planY, 1)
  test.wheel(planX, planY, -1, "Shift")
  local across = moved()
  test.match({ across.left > 0, across.up }, { true, 0 }, "Shift and the wheel scroll the plan across")
  test.wheel(planX, planY, -50, "Shift")
  local farthest = moved().left
  local shown = state().rects["hour:1:12"]
  test.match({ shown.x + shown.width <= plan.x + plan.width, shown.x > plan.x }, { true, true }, "the last hour in view")
  test.click(at("hour:1:12"))
  test.match(state().hour, "1:12", "a click on the last hour")
  test.wheel(planX, planY, -1, "Shift")
  test.match(moved().left, farthest, "no farther than the last hour")

  -- the bar at the bottom: a press at its left end goes back to the start, and a drag of its thumb moves the hours with it
  local barX, barY = panel.x + plan.x + 4, panel.y + plan.y + plan.height - 3
  test.click(barX, barY)
  test.match(moved().left, 0, "a press at the left of the bar")
  test.press(barX, barY)
  test.move(barX + plan.width / 4, barY)
  local dragged = moved().left
  test.move(barX + 2 * plan.width, barY)
  test.match({ dragged > 0, dragged < farthest, moved().left }, { true, true, farthest }, "a drag of the bar's thumb")
  test.release(barX + 2 * plan.width, barY)

  -- a slider that stands has its least value at its bottom. A press beside its knob brings the knob there, a press on the knob holds it where it
  -- is, Up and Down change it, a double click gives it its reset, and the level's bar beside it follows the number that the panel gives
  local standing = state().rects.stand
  test.match(standing.height > standing.width, true, "a slider that stands")
  local knobX, lowY = at("stand", 0.3, 0.8)
  local topY = panel.y + standing.y
  test.drag(knobX, lowY, knobX, topY - 20)
  test.match({ state().volume, state().kept }, { 1.0, 1.0 }, "the slider that stands, dragged to its top")
  test.click(knobX, topY + 11)
  test.match(state().volume, 1.0, "a press on the knob, off its middle")
  test.key("Down")
  test.match({ state().volume, state().kept }, { 0.9, 0.9 }, "Down on the slider that stands")
  test.key("Left")
  test.match(state().volume, 0.9, "Left on the slider that stands")
  test.wait(1)
  test.click(knobX, lowY)
  test.click(knobX, lowY)
  test.match({ state().volume, state().kept }, { 0.5, 0.5 }, "a double click gives the slider its reset")

  -- the content does not take a press on the bar over it, and Tab brings the element that it goes to into view, across too
  test.match(state().hour, "1:12", "the presses on the bar click no hour")
  test.click(at("hour:1:12"))
  test.key("Tab")
  local tabbed = state().rects["hour:1:12"]
  test.match({ moved().left < farthest, tabbed.x > plan.x }, { true, true }, "Tab scrolls to the next day's first hour")
  test.key("Shift+Tab")
  test.match(moved().left, farthest, "Shift+Tab scrolls back to the last hour")
  test.key("Left")
  test.match(moved().left < farthest, true, "Left scrolls the plan")
  test.key("Right")
  test.match(moved().left, farthest, "Right scrolls it back")
  test.key("Escape")
  test.wheel(planX, planY, 50, "Shift")

  -- each bar lights under the pointer, and the corner between the two is neither's: a press there scrolls nothing
  local rightX = panel.x + plan.x + plan.width - 4
  local function lights(x, y)
    test.move(panel.x + 5, panel.y + 5)
    local unlit = test.pixel(x, y)
    test.move(x, y)
    return test.pixel(x, y) ~= unlit
  end
  test.match({ lights(rightX, panel.y + plan.y + 8), lights(barX + 6, barY), lights(rightX, barY) }, { true, true, false }, "the plan's bars under the pointer")
  test.click(rightX, barY)
  test.match(moved(), { left = 0, up = 0 }, "a press on the corner between the bars")
  -- but it gives the element the keys, as a press in it beside what takes one does
  test.key("Right")
  test.match(moved().left > 0, true, "Right scrolls the plan that was pressed")
  test.key("Left")
  test.key("Escape")
  -- with maxHeight = 110, the tree is as tall as its rows, here src and readme, until they need more
  local tree, first, second = state().rects.tree, state().rects["tree:src"], state().rects["tree:readme:star"]
  test.match({ tree.height < 110, tree.y + tree.height >= second.y + second.height, tree.height < 3 * first.height }, { true, true, true }, "a tree as tall as its rows")
  -- a node's arrow lights under the pointer, as a clickable row does
  local ax, ay = at("tree:src:arrow", 0.5, 0.1)
  local unlit = test.pixel(ax, ay)
  test.move(ax, ay)
  test.match(test.pixel(ax, ay) ~= unlit, true, "a tree's arrow under the pointer")
  local _, srcY = at("tree:src")
  local arrowX = panel.x + state().rects["tree:src"].x + 14
  test.click(arrowX, srcY)
  test.match(state().open, { src = true }, "the opened node")
  test.click(at("tree:lib"))
  test.match(state().node, "lib", "the chosen node")
  -- an arrow only closes and opens its node: the chosen one stays chosen, also inside a node that closes
  test.click(arrowX, srcY)
  test.match({ state().open.src == nil, state().node }, { true, "lib" }, "the node that an arrow closed, and the chosen one")
  test.click(arrowX, srcY)
  test.match({ state().open.src, state().node }, { true, "lib" }, "the node that an arrow opened, and the chosen one")
  test.click(at("tree:lib"))

  -- every tree's rule (OpenECS-std DESIGN 5): with the ring on the chosen node itself, Right opens it when it is closed, and on an open
  -- node goes on to the parts of its row, its arrow and its marks, where Space presses the part; the ring keeps its place in the row as Up
  -- and Down choose other nodes
  test.key("Right")
  test.match(state().open, { src = true, lib = true }, "Right opens the chosen node")
  test.key("Right")
  test.key("Space")
  test.match(state().open, { src = true }, "the node closed with Space on its arrow")
  test.key("Space")
  test.match(state().open, { src = true, lib = true }, "the node opened with Space on its arrow")
  -- lib holds a hundred files, so the tree builds only the rows in view and near it: End brings the last into view, and builds it then
  local height = state().rects.tree.height
  test.match({ height > tree.height, height < 6 * first.height, state().rects["tree:f100"] == nil }, { true, true, true }, "a long tree is as tall as its maxHeight, and builds the rows in view")
  test.key("End")
  test.match(state().rects["tree:f100"] ~= nil, true, "a long tree builds the rows that come into view")
  test.key("Home")
  test.key("Down")
  test.match(state().node, "util", "the first child")
  -- back on lib, the ring is on its arrow: Left goes to the node itself, and Left there closes it
  test.key("Up")
  test.key("Left")
  test.key("Left")
  test.match(state().open, { src = true }, "Left closes the chosen node")
  test.key("Down")
  test.match(state().node, "readme", "the node below the closed one")

  -- README.md has no arrow, so Right goes to its mark, which Space turns on; Left goes back to the node itself, where Space does nothing
  test.key("Right")
  test.key("Space")
  test.match(state().starred, true, "Space on the mark")
  test.key("Left")
  test.key("Space")
  test.match(state().starred, true, "Space on the node itself")
  test.key("Right")
  test.key("Space")
  test.match(state().starred, false, "Space on the mark again")

  -- Return opens the chosen node, as a double click does: a second click on it, which the test counts on its clock; two clicks with a longer wait between do not, and
  -- a quick second click on a node's arrow toggles it twice and opens nothing
  test.key("Return")
  test.match(state().opened, "readme", "Return opens the chosen node")
  test.click(at("tree:main"))
  test.wait(0.6)
  test.click(at("tree:main"))
  test.match(state().opened, "readme", "two clicks apart open nothing")
  -- the computer is slow between the two clicks, which the test's clock does not count
  local slow = os.clock()
  while os.clock() - slow < 0.6 do
  end
  test.click(at("tree:main"))
  test.match(state().opened, "main", "a double click opens the node")
  test.click(panel.x + state().rects["tree:src"].x + 14, srcY)
  test.click(panel.x + state().rects["tree:src"].x + 14, srcY)
  test.match({ state().opened, state().open.src }, { "main", true }, "a double click on an arrow opens nothing")

  -- README.md's mark, at the end of its row, turns on and off with a click, and keeps the chosen node
  test.click(at("tree:main"))
  test.click(at("tree:readme:star"))
  test.match({ state().starred, state().node }, { true, "main" }, "a click turns a mark on, and chooses no node")
  test.click(at("tree:readme:star"))
  test.match(state().starred, false, "and another turns it off")
  -- its second mark is an icon, a padlock, as wide as it is high: a click locks the file and leaves the star, and another opens it
  local lock = state().rects["tree:readme:lock"]
  test.match(lock ~= nil and lock.width <= lock.height + 1, true, "an icon mark is a square")
  test.click(at("tree:readme:lock"))
  test.match({ state().locked, state().starred, state().node }, { true, false, "main" }, "a click on the icon locks the file")
  test.click(at("tree:readme:lock"))
  test.match(state().locked, false, "and another opens it")
  -- the press gave the mark the keys, so Tab goes on from its tree, and Shift+Tab comes back to the tree, where Up chooses the node above
  test.key("Tab")
  test.key("Shift+Tab")
  test.key("Up")
  test.match(state().node, "src", "Shift+Tab comes back to the tree of the pressed mark")
  test.click(at("tree:main"))
  -- each icon is a square a line of text high
  local barIcons = { "move", "turn", "scale", "rect", "shape", "play", "playNode", "pause", "step", "stop", "grid", "window", "axes", "target", "sparkle",
    "motion", "eyedropper" }
  local icons = { "eye", "eyeClosed", "lock", "lockOpen" }

  for _, name in ipairs(barIcons) do
    icons[#icons + 1] = name
  end

  for _, name in ipairs(icons) do
    local icon = state().rects["icon:" .. name]
    test.match(icon ~= nil and math.abs(icon.width - icon.height) <= 1 and icon.height > 8, true, "the icon " .. name)
  end

  -- each icon of a tool's bar draws in its colour inside its square: a point of a fine grid over the square shows it, as its strokes are a pixel thin, and the corner, where no
  -- icon draws, shows the panel
  for _, name in ipairs(barIcons) do
    local found = false

    for down = 1, 15 do
      for across = 1, 15 do
        found = found or test.pixel(at("icon:" .. name, across / 16, down / 16)) == "#E5C07B"
      end
    end

    test.match({ found, test.pixel(at("icon:" .. name, 0.02, 0.02)) }, { true, "#303030" }, "the icon " .. name .. " in its colour")
  end

  -- an SVG icon fills its square at any scale, so it grows with the text: across its middle, Move's line spans from near its left edge to
  -- near its right, where a grid drawn only at whole multiples of its cells would leave a margin at 1.25
  do
    local first, last
    for across = 0, 39 do
      if test.pixel(at("icon:move", (across + 0.5) / 40, 0.5)) ~= "#303030" then
        first, last = first or across, across
      end
    end
    test.match(first ~= nil and last - first >= 32, true, "the icon move fills its square: " .. tostring(first) .. " to " .. tostring(last))
  end

  -- each picture of a file or a folder draws in its colour, at the size that its width and height give; a label is written inside a page,
  -- below its middle, where a page without one shows the panel
  local fileIcons = { "folder", "folderPackage", "file", "fileText", "fileCode", "fileData", "fileNode", "fileSound", "fileFont", "fileShader", "fileSettings" }
  for _, name in ipairs(fileIcons) do
    local found = false

    for down = 1, 15 do
      for across = 1, 15 do
        found = found or test.pixel(at("icon:" .. name, across / 16, down / 16)) == "#E5C07B"
      end
    end

    test.match({ found, math.floor(state().rects["icon:" .. name].height / test.setting("ecs.scale") + 0.5) }, { true, 32 }, "the picture " .. name)
  end
  local function written(id)
    local any = false

    for across = 6, 10 do
      any = any or test.pixel(at(id, across / 16, 0.6)) ~= test.pixel(at(id, 0.5, 0.4))
    end

    return any
  end
  test.match({ written("icon:label"), written("icon:file") }, { true, false }, "a label is written inside its page")
  -- the plugin's own icon, a ring, draws in its colour at its edge, scaled from its grid of 8 to 32, and not in its middle
  test.match({ test.pixel(at("icon:ring", 0.5, 1 / 16)), test.pixel(at("icon:ring", 0.5, 0.5)) == test.pixel(at("icon:ring", 0.02, 0.02)) },
    { "#E5C07B", true }, "a registered icon")
  -- the plugin's SVG icon, a dot, draws in its colour in its middle and not at its corner
  test.match({ test.pixel(at("icon:dot", 0.5, 0.5)), test.pixel(at("icon:dot", 0.05, 0.05)) == test.pixel(at("icon:dot", 0.02, 0.02)) },
    { "#E5C07B", true }, "a registered SVG icon")

  -- a selector of icons: each choice is as wide as its icon with padding of 8 on both sides, and a click chooses it
  local tool, side = state().rects.tool, state().rects["icon:move"].height
  test.match(tool ~= nil and math.abs(tool.width - 3 * (side + 16 * test.setting("ecs.scale"))) <= 1, true, "a choice of an icon alone is as narrow as the icon")
  test.click(at("tool", 5 / 6))
  test.match(state().tool, "Scale", "a click on the third icon")
  test.click(at("tool", 1 / 6))
  test.match(state().tool, "Move", "a click on the first icon")

  -- the tooltip over each choice shows its own text and keys; the third has no text of its own, so it shows the selector's
  for i, shown in ipairs({ { text = "Move", keys = "W" }, { text = "Turn", keys = "E" }, { text = "The tool", keys = "R" } }) do
    test.move(at("tool", (2 * i - 1) / 6))
    test.wait(0.8)
    test.match({ state().tip, test.tooltip() }, { "tool", shown }, "the tooltip over choice " .. i)
  end

  test.move(panel.x + 5, panel.y + 5)
  -- a button's label of an icon and words is wider than the words by the icon, and its click locks the file, as the mark's does
  local button = state().rects.lockButton
  test.match(button ~= nil and button.width > button.height * 2, true, "a label of an icon and words")
  test.click(at("lockButton"))
  test.match(state().locked, true, "the button with an icon locks the file")
  test.click(at("lockButton"))
  test.match(state().locked, false, "and unlocks it")

  -- the rows: src, its children main and lib, then readme, with src open and lib closed; the tree's onDrag, onDragOver, onDrop and onMenu are
  -- Lua functions in Lua and C functions in C
  local src = state().rects["tree:src"]
  local height = state().rects["tree:lib"].y - state().rects["tree:main"].y
  local function row(i)
    return panel.x + src.x + src.width * 0.6, panel.y + src.y + src.height / 2 + height * (i - 1)
  end

  local function top(i)
    return panel.y + src.y + height * (i - 1) + 0.5
  end

  local left = panel.x + src.x + 0.5

  -- the tree chooses many nodes: Ctrl adds a node to the chosen ones or takes it out, and Shift chooses the shown nodes from the first chosen one to
  -- the pressed one. A click with a modifier takes the place as two numbers, as row's two results are cut to one before another argument
  local x, y

  local function chosen()
    local nodes = state().nodes
    table.sort(nodes)
    return { state().node, nodes }
  end

  test.click(row(1))
  test.match(chosen(), { "src", { "src" } }, "a press chooses one node")
  x, y = row(3)
  test.click(x, y, nil, "Ctrl")
  test.match(chosen(), { "lib", { "lib", "src" } }, "Ctrl adds a node")
  x, y = row(1)
  test.click(x, y, nil, "Ctrl")
  test.match(chosen(), { "lib", { "lib" } }, "Ctrl takes a chosen node out")
  x, y = row(4)
  test.click(x, y, nil, "Shift")
  test.match(chosen(), { "lib", { "lib", "readme" } }, "Shift chooses the nodes from the first chosen one")
  -- a press on one of the chosen nodes keeps them chosen, so a drag carries them all; a click on one of them, without a drag, chooses it
  -- alone (OpenECS-std DESIGN 5)
  test.press(x, y)
  test.match(chosen(), { "lib", { "lib", "readme" } }, "a press on a chosen node keeps the chosen ones")
  test.move(x, y - height / 2)
  x, y = row(1)
  test.move(x, y)
  test.release(x, y)
  test.match(chosen(), { "lib", { "lib", "readme" } }, "a drag of one of them keeps them chosen")
  test.click(row(3))
  test.match(chosen(), { "lib", { "lib" } }, "a click on one of them chooses it alone")
  -- without a chosen node, the first that Ctrl chooses is where Shift goes on from
  x, y = row(3)
  test.click(x, y, nil, "Ctrl")
  test.match(chosen(), { nil, {} }, "Ctrl takes the last chosen node out")
  test.click(x, y, nil, "Ctrl")
  test.click(row(2))
  test.match(chosen(), { "main", { "main" } }, "a press alone chooses one again")

  -- a node dragged onto the middle of another's row drops into it, and onto the upper quarter of a row before it. While it is dragged, the
  -- tree marks where it will land, as the core gives it dragOver, though the drag started in it: a box around the row it goes into, and a
  -- line along the top of the row it goes before. The rows beside them show what an unmarked row looks like
  local x, y = row(4)
  local toX, toY = row(1)
  test.press(x, y)
  test.move(x, y - height / 2)
  test.move(toX, toY)
  test.match(test.pixel(left, toY) ~= test.pixel(left, toY + height), true, "a box marks the row the node goes into")
  local accent = test.pixel(left, toY)
  test.release(toX, toY)
  test.match(test.pixel(left, toY) == test.pixel(left, toY + height), true, "the box goes with the drop")
  test.match(state().dropped, { node = "readme", where = "into", on = "src" }, "a drop into a node")
  x, y = row(2)
  toX, toY = row(3)
  test.press(x, y)
  test.move(x, y + height / 2)
  test.move(toX, toY - height * 0.4)
  test.match({ test.pixel(toX, top(3)) == accent, test.pixel(left, toY) ~= accent }, { true, true }, "a line marks the row the node goes before")
  test.release(toX, toY - height * 0.4)
  test.match(state().dropped, { node = "main", where = "before", on = "lib" }, "a drop before a node")

  -- the tree's onDragOver says where a node may land. src dragged onto the middle of main, its own child, is refused: no box marks main, and
  -- the release drops nothing
  x, y = row(1)
  toX, toY = row(2)
  test.press(x, y)
  test.move(x, y + height / 2)
  test.move(toX, toY)
  test.match(test.pixel(left, toY) ~= accent, true, "no box marks a landing that onDragOver refuses")
  test.release(toX, toY)
  test.match(state().dropped, { node = "main", where = "before", on = "lib" }, "a refused landing drops nothing")

  -- README.md dragged onto the middle of main, a file that holds nothing, goes after it, as onDragOver gives: a line marks main's bottom, and
  -- no box marks it
  x, y = row(4)
  test.press(x, y)
  test.move(x, y - height / 2)
  test.move(toX, toY)
  test.match({ test.pixel(left, toY) ~= accent, test.pixel(toX, top(3) - 1.5) == accent }, { true, true }, "a line marks the place that onDragOver gives")
  test.release(toX, toY)
  test.match(state().dropped, { node = "readme", where = "after", on = "main" }, "a drop at the place that onDragOver gives")

  -- a right click on a node chooses it and gives it to onMenu, which opens the core's menu about it at the pointer; its entry gets the node
  test.click(row(2))
  test.click(x, y, 3)
  test.match({ state().node, state().menuNode }, { "readme", "readme" }, "a right click chooses a node, and gives it to onMenu")
  test.match(test.menu(), { { label = "Rename", enabled = true, chosen = true }, { label = "Mark as" } }, "the node's menu")
  local menu = test.menu().rect
  test.match({ math.abs(menu.x - x) < 0.5, math.abs(menu.y - y) < 0.5 }, { true, true }, "the menu at the pointer")
  test.click(menu.x + 10, menu.y + 10)
  test.wait()

  -- the node that the entry renames shows a field in its row, which has the keys, with the whole name selected; Escape leaves the name, a name
  -- typed there is taken with Return, and the tree has the keys again
  test.match({ state().renaming, state().rects["tree:readme:name"] ~= nil }, { "readme", true }, "the node's menu's entry shows a field in its row")
  test.text("LICENSE")
  test.key("Escape")
  test.wait()
  test.match({ state().renaming == nil, state().renamed == nil, state().rects["tree:readme:name"] == nil }, { true, true, true }, "Escape leaves the name as it was")
  local function rename(name)
    test.click(x, y, 3)
    test.choose("Rename")
    test.wait()
    test.text(name)
    test.key("Return")
    test.wait()
    test.match({ state().renaming == nil, state().renamed, state().newName }, { true, "readme", name }, "Return takes the name")
  end
  rename("NOTES.md")
  test.key("Up")
  test.match(state().node, "lib", "the tree has the keys again")
  -- a name too long for the row is cut, and the node's marks stay at the row's end, in the tree
  rename(("a-long-name-"):rep(20) .. "end")
  local tree, star, lock = state().rects.tree, state().rects["tree:readme:star"], state().rects["tree:readme:lock"]
  test.match({ star.x > tree.x, lock.x + lock.width <= tree.x + tree.width }, { true, true }, "the marks stay in the row of a long name")
  rename("README.md")

  -- a press elsewhere leaves a name that did not change
  test.click(x, y, 3)
  test.choose("Rename")
  test.wait()
  test.click(at("cut"))
  test.wait()
  test.match({ state().renaming == nil, state().newName }, { true, "README.md" }, "a press elsewhere leaves the name")

  -- the picture's field: Escape and a press elsewhere leave it as it was; with Tab it gets the keys with the name selected up to its ending, so what
  -- is typed keeps the ending, and a press elsewhere takes the changed text, as Return does
  test.click(at("picture"))
  test.text("x")
  test.key("Escape")
  test.wait()
  test.match({ state().picture, state().left }, { "holiday.png", 1 }, "Escape leaves the text as it was")
  test.click(at("picture"))
  test.click(at("cut"))
  test.wait()
  test.match({ state().picture, state().left }, { "holiday.png", 2 }, "a press elsewhere leaves an unchanged text")
  test.click(at("picture"))
  test.key("Shift+Tab")
  test.key("Tab")
  test.wait()
  test.text("trip")
  test.click(at("cut"))
  test.wait()
  test.match({ state().picture, state().left }, { "trip.png", 3 }, "a press elsewhere takes a changed text")

  -- typing into an open menu searches it (OpenECS DESIGN 6.8): the menu shows the search at its top, and in one list the entries of every level
  -- whose labels hold it, whatever its case, those that start with it first, then those that only their place holds, each with the submenus
  -- it is in as its place; an entry that opens a submenu is not found itself
  test.click(x, y, 3)
  test.text("r")
  test.match(test.menu(), {
    search = "r",
    { label = "Rename", chosen = true },
    { label = "Draft", place = "Mark as", chosen = false },
    { label = "Done", place = "Mark as", chosen = false },
  }, "the entries that start with the search come first, and those whose place holds it last")
  test.text("A")
  test.match(test.menu(), { search = "rA", { label = "Draft", place = "Mark as", chosen = true } }, "the search's case does not matter")
  -- Backspace takes the last character off, Escape clears the search and shows the menu again, and the next Escape closes it
  test.key("Backspace")
  test.match(#test.menu(), 3, "Backspace takes a character off")
  test.key("Escape")
  test.match({ test.menu().search == nil, test.menu() }, { true, { { label = "Rename" }, { label = "Mark as" } } }, "Escape clears the search")
  test.text("mark")
  test.match(test.menu(), {
    search = "mark",
    { label = "Done", place = "Mark as", chosen = true },
    { label = "Draft", place = "Mark as" },
  }, "a submenu's name finds what it holds")
  test.match(#test.menu(), 2)
  test.key("Escape")
  test.text("zz")
  test.match(test.menu(), { search = "zz", { label = "No entry matches", enabled = false } }, "a search that finds nothing")
  test.key("Escape")
  test.key("Escape")
  test.match(test.menu(), nil, "the second Escape closes the menu")
  -- Return runs the chosen entry found, and Space types into the search, as it runs an entry only while nothing is typed
  test.click(x, y, 3)
  test.text("do")
  test.key("Space")
  test.match(test.menu(), { search = "do", { label = "Done", place = "Mark as", chosen = true } }, "Space with a search runs nothing")
  test.key("Return")
  test.match({ test.menu(), state().marked }, { nil, "done" }, "Return runs the entry found")
  -- a click runs an entry found: the search is the menu's first row, and the entry the second
  test.click(x, y, 3)
  test.text("dr")
  local found = test.menu().rect
  test.click(found.x + 10, found.y + found.height * 3 / 4)
  test.match({ test.menu(), state().marked }, { nil, "draft" }, "a click runs the entry found")

  -- the Table tab: the rows are sorted by name, a click on a title sorts by its column, and a second click reverses the order
  test.click(at("tab", 0.02))
  test.key("Right")
  test.key("Right")
  test.match(state().tab, "Table", "the tab of the table")
  test.match(state().first, "Apple", "the first row by name")
  local header, row = state().rects["table:header"], state().rects["table:1"]
  test.match(header.x, row.x, "the header over the rows")
  -- with maxHeight = 90, the table's part below its header is as tall as its three rows
  test.match(math.abs(state().rects.table.height - 3 * (state().rects["table:2"].y - row.y)) < 1, true, "a table as tall as its rows")
  test.click(at("table:title:name"))
  test.match({ state().sort, state().ascending }, { "name", false }, "the order reversed")
  test.match(state().first, "Cherry", "the first row, names reversed")
  test.click(at("table:title:price"))
  test.match({ state().sort, state().ascending, state().first }, { "price", true, "Banana" }, "the rows by price")

  -- a click on a row chooses it, and with Shift and Ctrl several, as in the tree
  test.click(at("table:2"))
  test.match({ state().row, state().rows }, { 2, { 2 } }, "the chosen row")
  local rowX, rowY = at("table:3")
  test.click(rowX, rowY, nil, "Shift")
  test.match({ state().row, state().rows }, { 2, { 2, 3 } }, "Shift chooses the rows from the first chosen one")
  test.click(rowX, rowY, nil, "Ctrl")
  test.match({ state().row, state().rows }, { 2, { 2 } }, "Ctrl takes a chosen row out")

  -- a graph's bars fill its width in the rows' order, each as high as its share of the highest: by price, the stock is 25, 40 and 12, and 10, 0 and 20
  -- are ordered, which stack on it; the line marks 20 across the bars
  local graph = state().rects.graph

  local function bar(index, fromBottom)
    return test.pixel(panel.x + graph.x + graph.width / 3 * (index - 0.5), panel.y + graph.y + graph.height * (1 - fromBottom))
  end

  test.match({ bar(1, 0.1), bar(2, 0.1), bar(3, 0.1) }, { "#61AFEF", "#61AFEF", "#61AFEF" }, "every bar starts at the bottom")
  test.match({ bar(2, 0.95), bar(1, 0.75), bar(3, 0.65) }, { "#61AFEF", "#98C379", "#98C379" }, "the highest bar fills the graph, and the second numbers stack on the first")
  test.match({ bar(1, 0.95) == bar(3, 0.95), bar(1, 0.95) ~= bar(1, 0.75) }, { true, true }, "lower bars end at their share of the highest")
  -- a bar's parts join without a seam, also where their edge falls between two pixels, as the first bar's does at the scale 1.25
  local seams = 0
  for index, stock in pairs({ 25, [3] = 12 }) do
    for pixel = -2, 2 do
      local color = bar(index, stock / 40 + pixel / graph.height)
      seams += (color == "#61AFEF" or color == "#98C379") and 0 or 1
    end
  end
  test.match(seams, 0, "nothing shows between the parts of a bar")
  -- it is read by pointing: the panel gets the number of the bar under the pointer, which stands on a lit strip as high as the graph, and none
  -- once the pointer is elsewhere, in the panel or out of it
  local unlit = bar(1, 0.95)
  test.move(at("graph", 0.1, 0.9))
  test.match({ state().bar, bar(1, 0.95) ~= unlit, bar(3, 0.95) == unlit }, { 1, true, true }, "the bar under the pointer, and lit")
  -- a larger text above moves the graph from under the pointer, which rests: it is over none then
  test.setSetting("ecs.fontSize", 28)
  test.wait()
  test.match(state().bar, 0, "no bar once the graph moved from under the pointer")
  test.setSetting("ecs.fontSize", nil)
  test.wait()
  graph = state().rects.graph
  test.move(at("graph", 0.95, 0.9))
  test.match({ state().bar, bar(1, 0.95) == unlit, bar(3, 0.95) ~= unlit }, { 3, true, true }, "another bar")
  test.move(at("table:1"))
  test.match({ state().bar, bar(3, 0.95) == unlit }, { 0, true }, "no bar beside the graph")
  test.move(at("graph", 0.5, 0.9))
  test.move(panel.x + 10, panel.y - 10)
  test.match(state().bar, 0, "no bar once the pointer left the panel")

  -- a section's child with slot = "heading" stands in its heading, at the heading's right
  local heading, clear = state().rects["notes:heading"], state().rects.clear
  test.match({ clear.y >= heading.y, clear.y + clear.height <= heading.y + heading.height + 1, math.abs(clear.x + clear.width - (heading.x + heading.width)) < 1 },
    { true, true, true }, "a button in a section's heading, at its right")
  test.click(at("clear"))
  test.click(at("fix"))
  test.match({ state().cleared, state().fixed }, { true, true }, "the buttons of a section's heading and of a notice")
  -- a section that ui keeps closes at a click on its heading, and its children go; the panel's saved state keeps it closed
  test.click(at("notes:heading", 0.3))
  test.match({ state().rects.warn == nil, saved().ui and saved().ui.folds.notes }, { true, false }, "a closed section that ui keeps, in the saved state")
  test.click(at("notes:heading", 0.3))
  test.match({ state().rects.warn ~= nil, saved().ui == nil }, { true, true }, "the section open again")

  -- a key element takes the next key press, also of a key that the tool runs something with: the core's prefix, and Tab with Ctrl. A key that runs
  -- something after the prefix, where the element's scope says that its key works, is asked about first, under its row
  local function asked()
    local shown = state()
    return { shown.shortcut, shown.question or false, shown.rects["shortcut:use"] ~= nil }
  end

  test.click(at("shortcut"))
  test.key("Alt+W")
  test.match(asked(), { "Alt+W", false, false }, "the prefix as a key")
  test.click(at("shortcut"))
  test.key("Ctrl+Tab")
  test.match(asked(), { "Ctrl+Tab", false, false }, "Tab with Ctrl as a key")
  test.click(at("shortcut"))
  test.key("M")
  test.match(asked(), { "Ctrl+Tab", 'M runs "Maximize".', true }, "a key that runs something after the prefix")
  test.match(state().rects["shortcut:question"].y >= state().rects.shortcut.y + state().rects.shortcut.height, true, "the question under the row")

  -- Escape, Cancel and a press elsewhere leave the key as it was, and another key comes in the place of the one that it asks about
  test.key("Escape")
  test.match(asked(), { "Ctrl+Tab", false, false }, "Escape")
  test.click(at("shortcut"))
  test.key("M")
  test.click(at("shortcut:cancel"))
  test.match(asked(), { "Ctrl+Tab", false, false }, "Cancel")
  test.click(at("shortcut"))
  test.key("M")
  test.click(at("title"))
  test.match(asked(), { "Ctrl+Tab", false, false }, "a press elsewhere")
  test.click(at("shortcut"))
  test.key("M")
  test.key("Shift+R")
  test.match(asked(), { "Ctrl+Tab", 'Shift+R runs "Reset layout".', true }, "another key that runs something")
  test.key("K")
  test.match(asked(), { "K", false, false }, "a key that runs nothing after the prefix")

  -- Return and Use it here take it, and give the keys back to the element, so Return waits for another one
  test.click(at("shortcut"))
  test.key("M")
  test.key("Return")
  test.match(asked(), { "M", false, false }, "Return takes the key")
  test.key("Return")
  test.key("X")
  test.click(at("shortcut:use"))
  test.match(asked(), { "X", false, false }, "the question's button takes the key")
  test.key("Return")
  test.key("N")
  test.match(asked(), { "N", false, false }, "the element has the keys again")

  -- Tab leaves the element, and the key before it stays
  test.click(at("shortcut"))
  test.key("Tab")
  test.key("Ctrl+B")
  test.match(asked(), { "N", false, false }, "a key after Tab")
end
