-- the button of a path opens the system's file dialog, whose answer goes to the panel as if it were typed. No code can close that dialog, so it may be
-- answered after its panel reloaded with its plugin, or closed: then the answer goes nowhere
return {
  preset = "preset.lua",
  run = function(test)
    -- the controls in Lua are in workspace 1, and those in C in workspace 2
    for number, type in ipairs({ "button.panel", "button_c.panel" }) do
      test.call("ecs.workspace.switch" .. number)
      local id

      for _, panel in ipairs(test.panels()) do
        id = panel.type == type and panel.id or id
      end

      local function browse()
        local box, button = test.rect(id), test.panel(id).test.rects["file:browse"]
        test.click(box.x + button.x + button.width / 2, box.y + button.y + button.height / 2)
        test.match(test.fileDialog(), { type = "openFile", filters = { { pattern = "lua" } } }, "the dialog of " .. type)
      end

      browse()
      test.fileDialog({ "/chosen.lua" })
      test.wait()
      test.match(test.panel(id).test.file, "/chosen.lua", "the chosen path of " .. type)

      browse()
      test.fileDialog({})
      test.wait()
      test.match(test.panel(id).test.file, "/chosen.lua", "a cancelled dialog of " .. type)

      browse()
      test.call("ecs.panel.reloadPlugin")
      test.wait()
      local file = test.panel(id).test.file
      test.fileDialog({ "/late.lua" })
      test.wait(0.1)
      test.match(test.panel(id).test.file, file, "a dialog answered after " .. type .. " reloaded")

      browse()
      test.call("ecs.layout.close")
      test.wait()
      test.fileDialog({ "/late.lua" })
      test.wait(0.1)

      -- a tool without panels ends, so this one comes back before the other closes
      test.call("ecs.layout.reopen")
    end

    test.match(test.errors(), {}, "the errors")
  end,
}
