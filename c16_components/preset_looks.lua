-- a component whose controls open something of their own, in a panel and in a popup; run it with: OpenECS --preset examples/c16_components/preset_looks.lua
---@type ecs.Preset
return {
  format = 5,
  name = "looks",
  version = "0.1.0",
  app = { id = "openecs.example.looks", name = "Looks" },
  depends = { components = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "components.looks" } } } } },
  },
}
