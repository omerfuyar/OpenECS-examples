-- a tab row with more tabs than it shows: it fades at the edge that hides tabs, and the tabs scrolled out of it reach over the groups beside
-- it, and take no press there
return {
  preset = "preset-tabs.lua",
  run = function(test)
    local canvas, alone = 17, 19
    local function groups()
      return test.session().workspaces[1].windows[1]
    end
    local function rowOf(id)
      local rect = test.rect(id)
      return rect.x, rect.y - 12
    end

    -- the first group's sixteen tabs would reach over both groups at its right, if its row showed them all
    test.match(#groups()[1].panels, 16, "the long tab row")

    -- a click on the second group's second tab shows its panel, and the first group stays as it is
    local x, y = rowOf(canvas)
    test.click(x + 180, y)
    test.match({ groups()[1].shown or 1, groups()[2].shown or 1 }, { 1, 2 }, "a click on a tab beside")

    -- a middle click there closes that group's panel
    test.click(x + 180, y, 2)
    test.match({ #groups()[1].panels, #groups()[2].panels }, { 16, 1 }, "a middle click on a tab beside")

    -- a press on the canvas alone in its group, below its grip and as high as the tab row, draws on it
    local rect = test.rect(alone)
    test.drag(rect.x + 60, rect.y + 22, rect.x + 100, rect.y + 100)
    test.match({ groups()[1].shown or 1, #test.panel(alone).state.strokes }, { 1, 1 }, "a press on the panel beside")

    -- whether the long row fades into its own colour at its left and its right edge: only where it hides tabs
    local long = test.rect(1)
    local rowY = long.y - 6
    local function isRow(x)
      -- the fade is not quite whole beside the edge, so a letter there, which a font puts where it likes, still shows a little
      local seen, row = test.pixel(x, rowY), test.setting("ecs.colorTabRow")
      for i = 2, 6, 2 do
        if math.abs(tonumber(seen:sub(i, i + 1), 16) - tonumber(row:sub(i, i + 1), 16)) > 16 then
          return false
        end
      end
      return true
    end
    local function fades()
      return { isRow(long.x + 1), isRow(long.x + long.width - 2) }
    end

    test.match(fades(), { false, true }, "the fades at the first tab")
    -- the wheel goes through the tabs; one in the middle shows whole between both fades, and the last one at the row's end
    for i = 1, 8 do
      test.wheel(long.x + 50, rowY, -1)
    end
    test.match({ groups()[1].shown, fades() }, { 9, { true, true } }, "the fades at a tab in the middle")
    for i = 1, 7 do
      test.wheel(long.x + 50, rowY, -1)
    end
    test.match({ groups()[1].shown, fades() }, { 16, { true, false } }, "the fades at the last tab")

    -- the row keeps the shown tab in view when it gets narrower: the ninth stays whole between the fades, and the last one at the end
    local function narrow(by)
      local group = groups()[1]
      local id = group.panels[group.shown].id
      local now = test.rect(id)
      local edge = now.x + now.width + 2
      test.drag(edge, now.y + 200, edge - by, now.y + 200)
      long = test.rect(id)
      return long.width < now.width - by / 2
    end
    test.match({ narrow(60), fades() }, { true, { true, false } }, "the last tab in a narrower row")
    for i = 1, 7 do
      test.wheel(long.x + 50, rowY, 1)
    end
    test.match({ groups()[1].shown, narrow(60), fades() }, { 9, true, { true, true } }, "a tab in the middle of a narrower row")
  end,
}
