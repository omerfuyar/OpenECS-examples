-- lists with columns, in Lua and in C alike: items stand beside each other, four that share the width or as many as fit; the arrows choose in all four
-- ways, and go on to the next list in the same column; Ctrl and Shift choose several; a drag moves an item to the left or the right of another; and
-- a long one builds only the rows in view

return {
  preset = "preset_tiles.lua",
  run = function(test)
    for number = 1, 2 do
      local name = number == 1 and "Lua" or "C"
      local panel = test.rect(number)

      local function state()
        return test.panel(number).test
      end

      local function middle(id)
        local rect = state().rects[id]
        return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
      end

      -- four of the shelf share its width, with a gap of 4 between them, and the fifth is below the first
      local rects = state().rects
      local one, two, five = rects["shelf:1"], rects["shelf:2"], rects["shelf:5"]
      test.match(math.abs(4 * one.width + 3 * 4 - rects.shelf.width) < 0.01, true, "the shelf's columns share its width in " .. name)
      test.match({ two.y == one.y, two.x - one.x - one.width, five.x == one.x, five.y - one.y - one.height }, { true, 4, true, 4 }, "the shelf's rows in " .. name)

      -- the palette has as many columns of 40 as fit, beside its scroll bar
      local columns = 1
      while rects["palette:" .. columns + 1].y == rects["palette:1"].y do
        columns += 1
      end
      test.match({ rects["palette:1"].width, columns > 8 }, { 40, true }, "the palette's tiles in " .. name)
      test.match(columns, math.floor((rects.palette.width - 12 + 4) / 44), "the palette's columns in " .. name)
      test.match(state().built < 1000, true, "the palette builds the rows in view in " .. name)

      -- the arrows go to the tile beside, above and below; where the last row has none below, Down goes to the last one
      test.click(middle("shelf:2"))
      test.match({ state().place, state().keys }, { 2, "shelf" }, "a press chooses, and gives the keys, in " .. name)
      for _, step in ipairs({ { "Right", 3 }, { "Down", 7 }, { "Left", 6 }, { "Up", 2 }, { "Right", 3 }, { "Down", 7 }, { "Down", 10 } }) do
        test.key(step[1])
        test.match({ state().place, state().keys }, { step[2], "shelf" }, step[1] .. " in the shelf in " .. name)
      end

      -- past the last row, Down goes on to the palette in the same column, and Up back; Right and Left go on past the last tile and the first
      test.key("Down")
      test.match({ state().first, state().keys }, { 2, "palette" }, "Down into the palette in " .. name)
      test.key("Up")
      test.match({ state().place, state().keys }, { 10, "shelf" }, "Up into the shelf in " .. name)
      test.key("Right")
      test.match({ state().first, state().keys }, { 1, "palette" }, "Right into the palette in " .. name)
      test.key("Left")
      test.match({ state().place, state().keys }, { 10, "shelf" }, "Left into the shelf in " .. name)

      -- Ctrl adds a tile and takes it out, and Shift chooses from the first chosen one; Up at the first row leaves the list above alone at its top
      test.click(middle("palette:3"))
      local x, y = middle("palette:" .. columns + 5)
      test.click(x, y, 1, "Ctrl")
      test.match({ state().chosen, state().first }, { { 3, columns + 5 }, columns + 5 }, "Ctrl adds a tile in " .. name)
      test.click(x, y, 1, "Ctrl")
      test.match({ state().chosen, state().first }, { { 3 }, 3 }, "Ctrl takes it out in " .. name)
      x, y = middle("palette:6")
      test.click(x, y, 1, "Shift")
      test.match({ state().chosen, state().first }, { { 3, 4, 5, 6 }, 3 }, "Shift chooses those between in " .. name)

      -- a press on what is chosen already is one more press, but no change; a press on the shelf, beside its tiles, keeps two presses from being a double click
      local presses, changes = state().presses, state().changes
      local besides = state().rects.shelf
      for i, step in ipairs({ { 6, "Shift", 0 }, { 3, nil, 1 }, { 3, nil, 1 }, { 5, "Shift", 2 }, { 5, "Shift", 2 }, { 5, "Ctrl", 3 } }) do
        test.click(panel.x + besides.x + besides.width - 3, panel.y + besides.y + besides.height - 3)
        x, y = middle("palette:" .. step[1])
        test.click(x, y, 1, step[2])
        test.match({ state().presses - presses, state().changes - changes }, { i, step[3] }, ("press %d on the palette in %s"):format(i, name))
      end

      -- the chosen tile stays in view as Down goes on, and the rows that are far away are not built
      test.click(middle("palette:3"))
      local steps = math.floor((1000 - 3) / columns)
      for _ = 1, steps do
        test.key("Down")
      end
      local last = 3 + steps * columns
      rects = state().rects
      local chosen, view = rects["palette:" .. last], rects.palette
      test.match({ state().first, chosen.y >= view.y, chosen.y + chosen.height <= view.y + view.height }, { last, true, true }, "Down goes on in " .. name)
      test.match({ rects["palette:1"] == nil, state().built < 1000 }, { true, true }, "the first rows are not built then in " .. name)

      -- Return puts the chosen colour on the shelf, as a double click does
      test.key("Return")
      test.wait()
      test.match({ #state().shelf, state().shelf[11] }, { 11, last }, "Return opens a tile in " .. name)

      -- a drag marks the side of the tile it would land at, and the drop puts the tile there: 1 after 3, then before 2
      local x1, y1 = middle("shelf:1")
      rects = state().rects
      local third = rects["shelf:3"]
      local right = panel.x + third.x + third.width - 1
      local before = test.pixel(right, panel.y + third.y + 1)
      test.press(x1, y1)
      test.move(x1 + 20, y1)
      test.move(right - 4, y1)
      test.match(test.pixel(right, panel.y + third.y + 1) ~= before, true, "the mark at the tile's right in " .. name)
      test.release(right - 4, y1)
      test.match({ state().shelf[1], state().shelf[2], state().shelf[3], state().place }, { 2, 3, 1, 3 }, "after the third in " .. name)
      local x3 = middle("shelf:3")
      test.drag(x3, y1, panel.x + rects["shelf:1"].x + 4, y1)
      test.match({ state().shelf[1], state().shelf[2], state().shelf[3], state().place }, { 1, 2, 3, 1 }, "before the first in " .. name)

      -- a press beside the tiles gives the list the keys and keeps the choice
      local shelf = rects.shelf
      test.click(panel.x + shelf.x + shelf.width - 3, panel.y + shelf.y + shelf.height - 3)
      test.match({ state().place, state().keys }, { 1, "shelf" }, "a press beside the tiles in " .. name)

      -- a tile dragged to the bottom edge of a shelf with more tiles than it shows scrolls it while it rests there, and lands at the end; at the top
      -- edge the shelf scrolls back
      test.click(middle("palette:" .. state().first))
      for _ = 1, 21 do
        test.key("Return")
      end
      test.wait()
      local count = #state().shelf
      shelf = state().rects.shelf
      local function shown(number)
        local tile = state().rects["shelf:" .. number]
        return tile.y >= shelf.y and tile.y + tile.height <= shelf.y + shelf.height
      end
      -- the shelf shows the place chosen last until the wheel moves it
      test.wheel(panel.x + shelf.x + 20, panel.y + shelf.y + 20, 20)
      test.wait()
      test.match({ shown(1), shown(count) }, { true, false }, "the last tile is out of view in " .. name)
      x1, y1 = middle("shelf:1")
      local bottom = panel.y + shelf.y + shelf.height - 6
      test.press(x1, y1)
      test.move(x1 + 20, y1)
      test.move(x1, bottom)
      test.waitUntil(function()
        return shown(count)
      end, 5)
      test.match(shown(1), false, "the edge scrolled the first tile out of view in " .. name)
      test.move(x1, panel.y + shelf.y + 6)
      test.waitUntil(function()
        return shown(1)
      end, 5)
      test.move(x1, bottom)
      test.waitUntil(function()
        return shown(count)
      end, 5)
      test.release(x1, bottom)
      test.match(state().place > count - 4, true, "the tile lands in the last row in " .. name .. ", at " .. state().place)
    end

    -- at another scale the panel is fewer units wide, so fewer columns fit, and the palette still shows what it showed at its top
    local was = {}
    for number = 1, 2 do
      local panel = test.rect(number)
      local palette = test.panel(number).test.rects.palette
      test.click(panel.x + palette.x + 60, panel.y + palette.y + 60)
      was[number] = test.panel(number).test.first
    end
    test.setSetting("ecs.scale", 1.5)
    test.wait()
    for number = 1, 2 do
      local state = test.panel(number).test
      local chosen, view = state.rects["palette:" .. was[number]], state.rects.palette
      test.match(chosen ~= nil, true, "the chosen tile is built at another scale")
      test.match({ chosen.width, chosen.y + chosen.height > view.y, chosen.y < view.y + view.height }, { 60, true, true }, "the chosen tile is in view at another scale")
    end
  end,
}
