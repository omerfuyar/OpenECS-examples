-- Run it with: OpenECS --fresh --preset examples/s8_gpu/preset_wave.lua
---@type ecs.Preset
return {
  format = 5,
  name = "wave",
  version = "0.1.0",
  app = { id = "openecs.example.wave", name = "Wave" },
  hint = "A text on a wave, which a plugin draws itself from draw's glyphs",
  depends = { wave_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "wave_c.panel" } } } } },
  },
}
