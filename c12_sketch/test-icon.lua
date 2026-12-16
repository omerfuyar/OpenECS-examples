-- every OS window of the tool shows the preset's icon, the main window and a pop-out window alike; a preset without one leaves the
-- system's default

return {
  preset = "preset.lua",
  run = function(test)
    test.match({ test.icon() }, { 32, 32 }, "the main window's icon")

    local canvas = test.session().workspaces[1].windows[1][1].panels[1].id
    test.click(test.rect(canvas).x + 300, test.rect(canvas).y + 300)
    test.call("ecs.layout.popOut")
    test.window(2)
    test.match({ test.icon() }, { 32, 32 }, "the pop-out window's icon")
  end,
}
