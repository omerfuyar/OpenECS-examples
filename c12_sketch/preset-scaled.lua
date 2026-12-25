-- A window at a scale of 2 and one that is popped out, for test-window-size.lua.
---@type ecs.Preset
return {
  format = 5,
  name = "scaled",
  version = "0.1.0",
  app = { id = "openecs.sketch.scaled", name = "Scaled" },
  depends = { sketch_lua = "0.1" },
  pluginsDir = ".",
  settings = { ["ecs.scale"] = 2, ["ecs.windowWidth"] = 1000, ["ecs.windowHeight"] = 1500 },
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "sketch_lua.canvas" } } },
          { size = 100, panels = { { type = "sketch_lua.clock" } } },
        },
        { width = 400, height = 300, panels = { { type = "sketch_lua.canvas" } } },
      },
    },
  },
}
