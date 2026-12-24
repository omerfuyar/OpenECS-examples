-- Run it with: OpenECS --preset examples/c17_misuses/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "misuses",
  version = "0.1.0",
  app = { id = "openecs.example.misuses", name = "Misuses" },
  hint = "L makes a Lua plugin's mistakes, C a C plugin's, T one on another thread; F fails, which is no mistake; a click breaks the glass",
  depends = { clumsy = "0.1", clumsy_c = "0.1" },
  pluginsDir = ".",
  keys = { L = "clumsy.makeMistakes", C = "clumsy_c.makeMistakes", T = "clumsy_c.workElsewhere", F = "clumsy.readClipboard" },
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "clumsy.view" } } },
          { panels = { { type = "clumsy_c.view" } } },
          { panels = { { type = "clumsy.glass" } } },
        },
      },
    },
  },
}
