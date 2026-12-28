-- the board in Lua, on workspace 1, as the checks that the C plugin passes too say
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, 1)

    -- a drag of a number holds the pointer; when its block goes meanwhile, as when a tool shows something else, the next move gives it back, so what is
    -- under it lights again
    local panel = test.rect(1)

    local function at(id, across)
      local rect = test.panel(1).test.rects[id]
      return panel.x + rect.x + rect.width * across, panel.y + rect.y + rect.height / 2
    end

    test.call("board.fill", 1)
    test.wait()
    local x, y = at("n1:value", 0.5)
    local overX, overY = at("fit", 0.05)
    local unlit = test.pixel(overX, overY)
    test.press(x, y)
    test.move(x + 10, y)
    test.call("board.fill", 0)
    test.wait()
    test.move(overX, overY)
    test.move(overX, overY + 1)
    test.match(test.pixel(overX, overY) ~= unlit, true, "the pointer is free once the dragged number is gone")
    test.release(overX, overY + 1)
  end,
}
