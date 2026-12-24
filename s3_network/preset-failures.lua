-- Run it with: OpenECS --fresh --preset examples/s3_network/preset-failures.lua
---@type ecs.Preset
return {
  format = 5,
  name = "failures",
  version = "0.1.0",
  app = { id = "openecs.example.network-failures", name = "Network failures" },
  hint = "The panel shows what net says of connections that fail",
  depends = { failures = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "failures.panel" } } } } },
  },
}
