-- The C canvas with the switch plugin, which disables it while it exports, for test-busy.lua.
---@type ecs.Preset
return {
  format = 5,
  name = "switch",
  version = "0.1.0",
  app = { id = "openecs.sketch.switch", name = "Switch" },
  depends = { sketch_c = "0.1", switch = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "sketch_c.canvas" } } } } },
  },
}
