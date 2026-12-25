-- a canvas's plugin reloads while its file dialog is open, which only the user can close: the plugin was told that nothing is chosen as its code
-- stopped, so what the user chooses then reaches nobody, and the new code's own dialogs work as before

local path = debug.getinfo(1, "S").source:match("^@(.*[/\\])") .. "three-strokes.txt"

return {
  preset = "preset.lua",
  run = function(test)
    -- the canvas in C is in workspace 1, and the one in Lua in workspace 2
    for workspace, plugin in ipairs({ "sketch_c", "sketch_lua" }) do
      test.call("ecs.workspace.switch" .. workspace)
      local before = #test.panels()

      test.key("Ctrl+O")
      test.match(test.fileDialog().type, "openFile", "the dialog of " .. plugin)
      test.call("ecs.panel.reloadPlugin")
      test.wait()
      test.fileDialog({ path })
      test.wait(0.1)
      test.match(#test.panels(), before, "the old code of " .. plugin .. " opens nothing")

      test.key("Ctrl+O")
      test.fileDialog({ path })
      test.waitUntil(function() return #test.panels() == before + 1 end, 5, "the canvas that the new code of " .. plugin .. " opens")
    end

    test.match(test.errors(), {}, "the errors")
  end,
}
