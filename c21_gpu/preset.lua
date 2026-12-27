-- Run it with: OpenECS --fresh --preset examples/c21_gpu/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "gpu",
  version = "0.1.0",
  app = { id = "openecs.example.gpu", name = "Triangle on the GPU" },
  depends = { triangle_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "triangle_c.panel" } } } } },
  },
}
