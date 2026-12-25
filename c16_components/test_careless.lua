-- a panel that closes without ui.forget leaves its state in ui, which passes it over: the answer to its file dialog goes nowhere, and ui's
-- inspector, which draws every panel again, draws the others
return {
  preset = "preset_careless.lua",
  run = function(test)
    local box = test.rect(2)

    local function browse()
      local button = test.panel(2).test.browse
      test.click(box.x + button.x + button.width / 2, box.y + button.y + button.height / 2)
    end

    browse()
    test.fileDialog({ "/chosen.txt" })
    test.wait()
    test.match(test.panel(2).test.file, "/chosen.txt", "the chosen path")

    browse()
    test.call("ecs.layout.close")
    test.wait()
    test.match(#test.panels(), 1, "the open panels")
    test.fileDialog({ "/late.txt" })
    test.wait(0.1)
    test.call("ui.inspect")
    test.wait()
    test.call("ui.inspect")
    test.match(test.panel(1).fault == nil, true, "the other panel goes on")
    test.match(test.errors(), {}, "the errors")
  end,
}
