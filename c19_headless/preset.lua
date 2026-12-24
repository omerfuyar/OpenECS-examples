-- Run it with: OpenECS --fresh --preset examples/c19_headless/preset.lua FILE...
-- and without windows with: OpenECS --fresh --headless --preset examples/c19_headless/preset.lua FILE...
---@type ecs.Preset
return {
  format = 5,
  name = "words",
  version = "0.1.0",
  app = { id = "openecs.example.words", name = "Words" },
  hint = "The words of each file that the command line names, or that is dropped on the panel; with --headless they go to standard output",
  depends = { words = "0.1" },
  pluginsDir = ".",
  open = "words.open", -- gets each file of the command line, with windows and without them
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "words.panel" } } } } },
  },
}
