-- a tab row with more tabs than it shows: the tabs scrolled out of it reach over the groups beside it, and take no press there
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
  end,
}
