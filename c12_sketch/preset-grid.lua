-- Seven canvases in three rows, whose dividers do not line up and whose sizes are not equal, for test-grid.lua.
---@type ecs.Preset
return {
  format = 1,
  name = "grid",
  version = "0.1.0",
  app = { id = "openecs.sketch.grid", name = "Grid" },
  depends = { sketch_lua = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "vertical",
          { split = "horizontal",
            { panels = { { type = "sketch_lua.canvas" } } },
            { panels = { { type = "sketch_lua.canvas" } } },
          },
          { split = "horizontal",
            { share = 3, panels = { { type = "sketch_lua.canvas" } } },
            { share = 1, panels = { { type = "sketch_lua.canvas" } } },
          },
          { split = "horizontal",
            { share = 2, panels = { { type = "sketch_lua.canvas" } } },
            { share = 5, panels = { { type = "sketch_lua.canvas" } } },
            { share = 3, panels = { { type = "sketch_lua.canvas" } } },
          },
        },
      },
    },
  },
}
