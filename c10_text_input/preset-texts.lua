-- Run it with: OpenECS --preset examples/c10_text_input/preset-texts.lua
---@type ecs.Preset
return {
  format = 5,
  name = "texts",
  version = "0.1.0",
  app = { id = "openecs.example.texts", name = "Texts" },
  hint = "Space changes a text's colour",
  depends = { texts = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "texts.panel" } } } } },
  },
}
