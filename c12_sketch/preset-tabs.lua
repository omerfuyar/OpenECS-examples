-- A group with more tabs than its row shows, beside a group with two tabs and beside a canvas alone in its group, for test-tabs-beside.lua.
---@type ecs.Preset
return {
  format = 5,
  name = "tabs",
  version = "0.1.0",
  app = { id = "openecs.sketch", name = "Sketch" },
  depends = { sketch_lua = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = {
            { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" },
            { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" },
            { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" },
            { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" }, { type = "sketch_lua.clock" },
          } },
          { panels = { { type = "sketch_lua.canvas" }, { type = "sketch_lua.clock" } } },
          { panels = { { type = "sketch_lua.canvas" } } },
        },
      },
    },
  },
}
