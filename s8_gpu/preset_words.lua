-- Run it with: OpenECS --fresh --preset examples/s8_gpu/preset_words.lua
---@type ecs.Preset
return {
  format = 5,
  name = "words",
  version = "0.1.0",
  app = { id = "openecs.example.words", name = "Words" },
  hint = "The same text in several styles and colours, drawn by gpu on the left and by draw on the right",
  depends = { words = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "words.gpu" } } },
          { panels = { { type = "words.draw" } } },
        },
      },
    },
  },
}
