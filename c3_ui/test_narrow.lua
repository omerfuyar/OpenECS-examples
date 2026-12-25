-- the controls in narrow panels, in Lua and in C alike: a tooltip goes past its panel's edge, two numbers of a property keep their digits, and
-- a row goes on to a next line where a control has no room beside the others; tabs that do not fit fade at the edge that hides them

return {
  preset = "preset_narrow.lua",
  run = function(test)
    -- a tooltip is not cut by its narrow panel: ui shows it in a popup, which goes past the panel's right edge, over the panel beside it
    for number = 1, 2 do
      local panel = test.rect(number)
      local button = test.panel(number).test.rects.button
      test.move(panel.x + button.x + button.width / 2, panel.y + button.y + button.height / 2)
      test.wait(0.8)
      local tip = test.popup(1)
      test.match(tip.x + tip.width > panel.x + panel.width, true, "the tooltip past the edge of panel " .. number)
      test.move(panel.x + 2, panel.y + panel.height - 2)
    end

    -- the two numbers of Place are beside each other where each has room for four digits, and else below each other, as wide as each other,
    -- and the row is as tall as its lines
    for number = 1, 5 do
      local rects = test.panel(number).test.rects
      local row, x, y = rects.placeRow, rects.placeX, rects.placeY
      local below = number < 3
      test.match({ y.y >= x.y + x.height, y.x > x.x, math.abs(x.width - y.width) < 0.01 }, { below, not below, true }, "the numbers' places in panel " .. number)
      test.match(row.height >= (below and 2 or 1) * x.height and row.y + row.height >= y.y + y.height, true, "the height of the numbers' row in panel " .. number)
      test.match(x.width > 40, true, "a number's room in panel " .. number)
    end

    -- a row with one control does so too: the button beside a dropdown is below it, and not cut off at the panel's edge
    for number = 1, 2 do
      local panel, rects = test.rect(number), test.panel(number).test.rects
      local fruit, find = rects.fruit, rects.find
      test.match({ find.y >= fruit.y + fruit.height, find.x + find.width <= panel.width }, { true, true }, "the button beside a dropdown in panel " .. number)
    end

    -- tabs that do not fit fade into the panel at the edge that hides some, as the line under them shows, and the chosen one shows whole with the
    -- start of the next beside it, so clicks go through all of them
    for number = 1, 2 do
      local panel, row = test.rect(number), test.panel(number).test.rects.tab

      local function fadesAt(across)
        local color = test.pixel(panel.x + row.x + across, panel.y + row.y + row.height - 1)
        local ground = test.setting("ecs.colorPanel")
        return math.abs(tonumber(color:sub(2, 3), 16) - tonumber(ground:sub(2, 3), 16)) < 4
      end

      for i, step in ipairs({ { nil, "Options", false, true }, { 0.9, "About", true, true }, { 0.95, "Table", true, false }, { 0.3, "About", true, true },
        { 0.05, "Options", false, true } }) do
        if step[1] then
          test.click(panel.x + row.x + row.width * step[1], panel.y + row.y + row.height / 2)
        end

        test.match({ test.panel(number).test.tab, fadesAt(1), fadesAt(row.width - 1) }, { step[2], step[3], step[4] },
          ("the tabs of panel %d at step %d"):format(number, i))
      end
    end

    -- what a number's field shows, as the colours of its points, with the pointer away from it
    local function look(number, id)
      local panel, rect, colors = test.rect(number), test.panel(number).test.rects[id], {}
      test.move(panel.x + 2, panel.y + 2)

      for down = 6, rect.height - 6, 2 do
        for across = 4, rect.width - 4, 1 do
          colors[#colors + 1] = test.pixel(panel.x + rect.x + across, panel.y + rect.y + down)
        end
      end

      return table.concat(colors)
    end

    local function middle(number, id)
      local panel, rect = test.rect(number), test.panel(number).test.rects[id]
      return panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2
    end

    local function tooltip(number, id)
      test.move(middle(number, id))
      test.wait(0.8)
      return test.tooltip()
    end

    -- where a number has no room for its digits after the point, they go first, a half rounded up, and its tooltip gives the whole number
    for number = 3, 4 do
      for id, expected in pairs({ placeX = { "128.25", "128.3" }, placeY = { "-1234.567", "-1235" } }) do
        test.match(tooltip(number, id), { text = expected[1] }, id .. "'s tooltip in panel " .. number)
        local before = look(number, id)
        test.click(middle(number, id))
        test.key("Ctrl+A")
        test.text(expected[2])
        test.key("Return")
        test.key("Escape")
        test.match(look(number, id) == before, true, ("%s shows as %s in panel %d"):format(expected[1], expected[2], number))
        test.match(tooltip(number, id), nil, id .. " shows whole now, so it has no tooltip, in panel " .. number)
      end
    end

    -- in a wide panel it shows whole, and has no tooltip of its own
    test.match(tooltip(5, "placeX"), nil, "the tooltip of a number that shows whole")
  end,
}
