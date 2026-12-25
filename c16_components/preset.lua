-- Run it with: OpenECS --preset examples/c16_components/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "components",
  version = "0.1.0",
  app = { id = "openecs.example.components", name = "Components" },
  hint = "Three counters of one component, each with its own ids and number; {ecs.workspace.switch2} shows the same in C",
  depends = { components = "0.1", components_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "components.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "components_c.panel" } } } } },
  },
}
