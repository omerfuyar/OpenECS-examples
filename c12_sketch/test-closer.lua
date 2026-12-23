-- a panel that closes itself while it draws misuses ecs.layout.close: it faults and stays, and the canvas beside it draws on
return {
  preset = "preset-closer.lua",
  run = function(test)
    test.wait()
    test.match(test.panel(2), { type = "closer.panel" })
    assert(test.panel(2).fault and test.panel(2).fault:find("cannot open, move or close panels", 1, true), test.panel(2).fault)
    assert(test.panel(2).fault:find("closer/init%.lua:%d+"), "the stack trace names the plugin's file by the plugin and its path in the plugin's folder")
    -- the placeholder shows the misuse wrapped to its width: its right padding stays empty, and text reaches the right half; where each
    -- line breaks depends on the font, so the right half is looked at whole
    local rect = test.rect(2)
    local empty = test.pixel(rect.x + rect.width - 4, rect.y + rect.height - 4)
    local inside, padding = 0, 0
    for y = rect.y + 20, rect.y + math.min(rect.height - 20, 400), 3 do
      for x = rect.x + math.floor(rect.width / 2), rect.x + rect.width - 20, 4 do
        inside = inside + (test.pixel(x, y) ~= empty and 1 or 0)
      end
      padding = padding + (test.pixel(rect.x + rect.width - 6, y) ~= empty and 1 or 0)
    end
    assert(inside > 0 and padding == 0, ("the misuse wraps: %d pixels of text in the right half, %d in the padding"):format(inside, padding))
    test.match(test.panel(1), { type = "sketch_lua.canvas" })
    assert(test.panel(1).fault == nil, test.panel(1).fault)

    -- a test fails on a misuse unless it takes it
    local misuses = test.misuses()
    assert(#misuses == 1 and misuses[1]:find("cannot open, move or close panels", 1, true), misuses[1])
  end,
}
