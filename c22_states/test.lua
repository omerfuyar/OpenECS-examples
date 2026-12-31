-- the diagram in Lua, on workspace 1, as the checks that the C plugin passes too say
local checks = dofile(debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "checks.lua")

return {
  preset = "preset.lua",
  run = function(test)
    checks(test, 1)

    -- an arrow's tooltip shows while the pointer rests on it
    local panel, rect = test.rect(1), test.panel(1).test.rects.knock
    test.move(panel.x + rect.x + rect.width / 2, panel.y + rect.y + rect.height / 2)
    test.wait(1)
    test.match(test.tooltip().text, "knock, from closed to closed", "an arrow's tooltip")
  end,
}
