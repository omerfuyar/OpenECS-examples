-- the services that take a canvas, from C and from Lua alike: a test gives them a panel's handle, which eachCanvas passes to its function
return {
  preset = "preset.lua",
  run = function(test)
    -- the canvases of a type in every workspace
    local function canvases(type)
      local count = 0
      for _, workspace in ipairs(test.session().workspaces) do
        for _, window in ipairs(workspace.windows) do
          local function walk(node)
            for _, panel in ipairs(node.panels or {}) do
              count = count + (panel.type == type and 1 or 0)
            end
            for _, child in ipairs(node) do
              walk(child)
            end
          end
          walk(window)
        end
      end
      return count
    end

    for workspace, plugin in ipairs({ "sketch_c", "sketch_lua" }) do
      test.call("ecs.workspace.switch" .. workspace)
      local id = test.session().workspaces[workspace].windows[1][1].panels[1].id
      -- a handle stays valid after the function that got it returns, while its panel is open
      local panel
      test.call(plugin .. ".eachCanvas", function(canvas)
        if canvas.id == id then
          panel = canvas
        end
      end)
      local rect = test.rect(id)

      test.match(test.call(plugin .. ".strokeCount", panel), 0, plugin .. ": no strokes at first")
      test.drag(rect.x + 40, rect.y + 50, rect.x + 240, rect.y + 50)
      test.match(test.call(plugin .. ".strokeCount", panel), 1, plugin .. ": the stroke is counted")

      -- a buffer comes back to Lua as a string.buffer, a string from a Lua plugin; tostring gives its bytes either way
      local ppm = tostring(test.call(plugin .. ".pixels", panel))
      local width, height = ppm:match("^P6\n(%d+) (%d+)\n255\n")
      test.match(width ~= nil, true, plugin .. ": the pixels are a PPM image")
      test.match(#ppm, #("P6\n" .. width .. " " .. height .. "\n255\n") + width * height * 3, plugin .. ": with three bytes for each pixel")

      -- a canvas opened beside, and the canvas of the third workspace, are the others that closeOthers closes
      test.call(plugin .. ".openBeside", panel)
      local before = canvases(plugin .. ".canvas")
      test.match(before >= 2, true, plugin .. ": the canvas beside is open")
      test.match(test.call(plugin .. ".closeOthers", panel), before - 1, plugin .. ": closeOthers counts what it closed")
      test.match(canvases(plugin .. ".canvas"), 1, plugin .. ": only the canvas itself is left")

      -- showCanvas finds an open canvas by its type, with ecs.layout.findByType, and focuses it rather than opening another: with a
      -- second canvas opened beside, which has the focus, it focuses the first, which comes first in the layout
      test.call(plugin .. ".openBeside", panel)
      test.call(plugin .. ".showCanvas")
      test.match({ test.session().workspaces[workspace].focus, canvases(plugin .. ".canvas") }, { id, 2 }, plugin .. ": showCanvas focuses an open canvas")
    end

    -- a canvas open only in another workspace is left there: showCanvas opens one in the current workspace, whose number
    -- panel.workspace tells, and stays in it. The C workspace has no canvas of sketch_lua's, and the Lua workspace none of sketch_c's.
    for workspace, plugin in ipairs({ "sketch_lua", "sketch_c" }) do
      test.call("ecs.workspace.switch" .. workspace)
      local before = canvases(plugin .. ".canvas")
      test.call(plugin .. ".showCanvas")
      local here = 0
      test.call(plugin .. ".eachCanvas", function(canvas)
        here = here + (canvas.workspace == workspace and 1 or 0)
      end)
      test.match({ test.session().currentWorkspace, canvases(plugin .. ".canvas"), here }, { workspace, before + 1, 1 },
        plugin .. ": showCanvas opens a canvas in this workspace")
    end
  end,
}
