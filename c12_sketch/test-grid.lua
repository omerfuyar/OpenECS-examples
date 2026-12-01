-- a divider under the pointer is highlighted with a line of the accent colour, and where splits meet, their crossing too; a press a
-- little beside a divider's gap grabs it; and a dragged divider lines up with a divider of the same direction that it comes near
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
  end,
}
