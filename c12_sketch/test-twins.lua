-- the same stroke on the C canvas and on the Lua canvas saves the same points
return {
  preset = "preset.lua",
  run = function(test)
    test.call("ecs.workspace.switch3")
    local canvases = test.session().workspaces[3].windows[1][1]
    local c = test.rect(canvases[1].panels[1].id)
    local lua = test.rect(canvases[2].panels[1].id)

    test.drag(c.x + 50, c.y + 60, c.x + 200, c.y + 150)
    test.drag(lua.x + 50, lua.y + 60, lua.x + 200, lua.y + 150)

    canvases = test.session().workspaces[3].windows[1][1]
    local cStrokes = canvases[1].panels[1].state.strokes
    local luaStrokes = canvases[2].panels[1].state.strokes
    test.match(#cStrokes, 1, "strokes on the C canvas")
    test.match(luaStrokes, { { points = cStrokes[1].points, size = cStrokes[1].size } })

    -- each canvas counts its changes since its last save in a badge after its title, in the theme's warning colour, set from C and from Lua alike;
    -- a lone canvas shows its grip, with the badge, all the time
    local warning = test.setting("ecs.colorWarning") .. "FF"
    test.match(test.panel(canvases[1].panels[1].id), { badge = "1", badgeColor = warning }, "the C canvas's badge")
    test.match(test.panel(canvases[2].panels[1].id), { badge = "1", badgeColor = warning }, "the Lua canvas's badge")
    test.drag(lua.x + 50, lua.y + 160, lua.x + 200, lua.y + 200)
    test.match(test.panel(canvases[2].panels[1].id).badge, "2", "a second change")
  end,
}
