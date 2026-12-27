-- the board in C, on workspace 2, passes the checks of the board in Lua: ui's macros describe the same elements, and write what each one got at the
-- next draw
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch2")
    test.wait(0.2)

    -- the same elements have the same places in both panels, before anything is pressed
    test.match(test.panel(2).test.rects, test.panel(1).test.rects, "the elements' places in C and in Lua")

    -- a press on the title of the block that is chosen already is one more press on the board, but changes nothing on it
    local panel, rects = test.rect(2), test.panel(2).test.rects
    local function press(x, y, presses, changes, name)
      test.click(panel.x + x, panel.y + y)
      test.match({ test.panel(2).test.presses, test.panel(2).test.changes }, { presses, changes }, name)
    end
    press(rects.add.x + 12, rects.add.y + 8, 1, 1, "a press on a block")
    press(rects.add.x + rects.add.width - 12, rects.add.y + 8, 2, 1, "a press on the block again")
    press(rects.board.x + 600, rects.board.y + 400, 3, 2, "a press beside the blocks")
    checks(test, 2)
  end,
}
