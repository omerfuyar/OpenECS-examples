-- What a run without windows has none of, asked for from Lua and from C.
-- Run it with: OpenECS --fresh --headless --preset examples/c19_headless/preset_asks.lua
---@type ecs.Preset
return {
  format = 5,
  name = "asks",
  version = "0.1.0",
  app = { id = "openecs.example.asks", name = "Asks" },
  hint = "Run it with --headless: with windows it asks for nothing",
  depends = { asks = "0.1", asks_c = "0.1", panels = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
