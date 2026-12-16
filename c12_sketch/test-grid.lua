-- a divider under the pointer is highlighted with a line of the accent colour, and where splits meet, their crossing too; a press a
-- little beside a divider's gap grabs it; and a dragged divider lines up with a divider of the same direction that it comes near, with
-- the places where its split's panels are all equal, and with the middle of the two panels beside it, and shows it with a thicker line and a
-- label naming the share; a divider passed while a panel holds the pointer is none of these
return {
  preset = "preset-grid.lua",
  run = function(test)
    local gap = test.setting("ecs.dividerSize") * test.setting("ecs.scale")
    local window = test.session().workspaces[1].windows[1]
    local topLeft, bottomLeft = window[1][1].panels[1].id, window[2][1].panels[1].id
    local accent = test.setting("ecs.colorAccent"):sub(1, 7)

    -- the top row's divider, in the middle of its gap, halfway down the top row
    local a = test.rect(topLeft)
    local x, y = a.x + a.width + gap / 2, a.y + a.height / 2
    local background = test.pixel(x, y)
    test.match(background ~= accent, true, "a divider is plain while the pointer is away")
    test.move(x, y)
    test.match(test.pixel(x, y), accent, "the divider under the pointer is highlighted")

    -- the crossing of the top row's divider with the divider between the rows
    local crossY = a.y + a.height + gap / 2
    test.move(x, crossY)
    test.match({ test.pixel(x, crossY), test.pixel(x - gap / 2, crossY) }, { accent, accent }, "where splits meet, the crossing is highlighted")
    test.move(a.x + 40, a.y + 40)
    test.match(test.pixel(x, y), background, "and plain again once the pointer leaves")

    -- a panel that got a press holds the pointer while the button is held, as while a slider is dragged: the divider that it passes is not
    -- highlighted and takes no move, so the pointer keeps its shape; the move goes to the panel (DESIGN 6.3)
    test.press(a.x + 40, y)
    test.move(x, y)
    test.match(test.pixel(x, y), background, "a divider passed while a panel holds the pointer is not highlighted")
    test.release(x, y)

    -- a press a layout unit inside the canvas, beside the gap, still drags the divider
    test.drag(a.x + a.width - 1, y, a.x + a.width - 31, y)
    test.match(math.abs(test.rect(topLeft).width - (a.width - 30)) <= 1, true, "a press beside the gap drags the divider")

    -- dragged near the bottom row's divider, the top row's divider lines up with it; further away, it does not
    a = test.rect(topLeft)
    local b = test.rect(bottomLeft)
    local bottomX = b.x + b.width + gap / 2
    test.drag(a.x + a.width + gap / 2, y, bottomX - 4, y)
    test.match(test.rect(topLeft).width, b.width, "the divider lines up with the one below it")
    a = test.rect(topLeft)
    test.drag(a.x + a.width + gap / 2, y, bottomX - 20, y)
    test.match(math.abs(test.rect(topLeft).width - (b.width - 20)) <= 1, true, "further away, it does not")

    -- while a dragged divider is lined up, its line is thicker, 4 layout units, as wide as the gap, and so is the line of the divider it lines
    -- up with; a line of 2 leaves the gap's edge plain. 8 layout units away, it lines up
    local topRight = test.rect(window[1][2].panels[1].id)
    local middleY = b.y + b.height / 2
    a = test.rect(topLeft)
    test.press(a.x + a.width + gap / 2, y)
    test.move(bottomX - 30, y)
    test.match({ test.pixel(bottomX - 30 + gap / 2 - 0.5, y), test.pixel(bottomX + gap / 2 - 0.5, middleY) }, { background, background },
      "a divider that is not lined up has a thin line, and marks no other")
    test.move(bottomX - 8, y)
    test.match({ test.pixel(bottomX + gap / 2 - 0.5, y), test.pixel(bottomX + gap / 2 - 0.5, middleY) }, { accent, accent },
      "the lined-up divider and the one below it have thick lines")
    test.release(bottomX - 8, y)
    test.match(test.rect(topLeft).width, b.width, "it lines up 8 layout units away")

    -- near half of its row, a label at the middle of its line names the share
    local halfX = a.x + (topRight.x + topRight.width - a.x) / 2
    local labelX = halfX + gap / 2 + 6
    test.press(bottomX, y)
    test.move(halfX - 30, y)
    local plain = test.pixel(labelX, y)
    test.move(halfX - 10, y)
    test.match({ test.pixel(halfX + gap / 2 - 0.5, y - 40), test.pixel(labelX, y) ~= plain }, { accent, true }, "a thick line and a label at a half")
    test.release(halfX - 10, y)
    test.match(test.pixel(labelX, y), plain, "the label goes with the drag")

    -- the bottom row's three panels, whose widths are 2, 5 and 3 tenths of the row
    local ids = { window[3][1].panels[1].id, window[3][2].panels[1].id, window[3][3].panels[1].id }
    local rowY = test.rect(ids[1]).y + test.rect(ids[1]).height / 2

    local function widths()
      return { test.rect(ids[1]).width, test.rect(ids[2]).width, test.rect(ids[3]).width }
    end

    -- the middle of the gap after a panel
    local function divider(i)
      local r = test.rect(ids[i])
      return r.x + r.width + gap / 2
    end

    -- each width is near what is expected; sizes may move by a pixel as the layout rounds them
    local function check(expected, message)
      local actual, near = widths(), {}

      for i = 1, 3 do
        near[i] = math.abs(actual[i] - expected[i]) <= 1
      end

      test.match(near, { true, true, true }, message .. ": " .. table.concat(actual, ", "))
    end

    local first, last = test.rect(ids[1]), test.rect(ids[3])
    local rowX, rowWidth = first.x, last.x + last.width - first.x
    local third = (rowWidth - gap * 2) / 3

    -- dragged near two thirds of the row, the second divider makes the last panel a third; the first panel stays
    local before = widths()
    test.drag(divider(2), rowY, rowX + third * 2 + gap * 1.5 - 4, rowY)
    check({ before[1], before[2] + before[3] - third, third }, "the second divider lines up with two thirds")

    -- dragged near a third, the first divider makes the three panels equal
    test.drag(divider(1), rowY, rowX + third + gap / 2 + 4, rowY)
    check({ third, third, third }, "the first divider lines up with a third")

    -- with the second divider further right, the first one lines up with the middle of the two panels beside it
    test.drag(divider(2), rowY, rowX + rowWidth * 0.85, rowY)
    before = widths()
    local pair = (before[1] + before[2]) / 2
    test.drag(divider(1), rowY, rowX + pair + gap / 2 - 4, rowY)
    check({ pair, pair, before[3] }, "the first divider lines up with the middle of the panels beside it")
  end,
}
