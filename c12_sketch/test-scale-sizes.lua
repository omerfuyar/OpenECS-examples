-- a fixed size is in layout units, so it follows ecs.scale as what the panel shows does: the clock of 260 is 390 pixels wide at 1.5 and
-- 195 at 0.75; a drag of its divider gives the session its new size in layout units, and leaves the clock at least 32 of them

return {
  preset = "preset.lua",
  run = function(test)
    local window = test.session().workspaces[1].windows[1]
    local canvas, clock = window[1].panels[1].id, window[2].panels[1].id

    local function near(a, b)
      return math.abs(a - b) <= 1
    end

    for _, scale in ipairs({ 1, 1.5, 0.75 }) do
      test.setSetting("ecs.scale", scale)
      local width = test.rect(clock).width
      test.match(near(width, 260 * scale), true, "the clock's width at " .. scale .. ": " .. width)
    end

    -- at 0.75, the divider dragged 30 pixels to the left makes the clock 40 layout units wider
    local gap = test.setting("ecs.dividerSize") * 0.75
    local rect = test.rect(canvas)
    local x, y = rect.x + rect.width + gap / 2, rect.y + rect.height / 2
    test.drag(x, y, x - 30, y)
    local size = test.session().workspaces[1].windows[1][2].size
    test.match(near(size, 300), true, "the clock's size after the drag: " .. size)

    -- dragged to the window's right edge, the clock keeps 32 layout units, 24 pixels
    rect = test.rect(canvas)
    x = rect.x + rect.width + gap / 2
    test.drag(x, y, x + 2000, y)
    test.match(near(test.session().workspaces[1].windows[1][2].size, 32), true, "the clock's least size")
    test.match(near(test.rect(clock).width, 24), true, "the clock's least width: " .. test.rect(clock).width)
  end,
}
