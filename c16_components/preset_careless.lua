-- Run it with: OpenECS --preset examples/c16_components/preset_careless.lua
---@type ecs.Preset
return {
  format = 5,
  name = "careless",
  version = "0.1.0",
  app = { id = "openecs.example.careless", name = "Careless" },
  hint = "The panel at the right does not tell ui that it closes",
  depends = { components = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { split = "horizontal", { panels = { { type = "components.panel" } } }, { panels = { { type = "components.careless" } } } } } },
  },
}
