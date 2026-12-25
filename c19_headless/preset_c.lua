-- The same tool in C. Run it with: OpenECS --fresh --preset examples/c19_headless/preset_c.lua FILE...
-- and without windows with: OpenECS --fresh --headless --preset examples/c19_headless/preset_c.lua FILE...
---@type ecs.Preset
return {
  format = 5,
  name = "words_c",
  version = "0.1.0",
  app = { id = "openecs.example.words_c", name = "Words in C" },
  hint = "The words of each file that the command line names, or that is dropped on the panel; with --headless they go to standard output",
  depends = { words_c = "0.1" },
  pluginsDir = ".",
  open = "words_c.open",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "words_c.panel" } } } } },
  },
}
