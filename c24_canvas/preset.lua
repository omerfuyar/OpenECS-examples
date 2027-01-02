-- Run it with: OpenECS --preset examples/c24_canvas/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "canvas",
  version = "0.1.0",
  app = { id = "openecs.example.canvas", name = "Sprite" },
  hint = "Click a pixel to paint it or to take it away; the wheel zooms, the middle button or a drag with Alt moves the picture, and F shows it whole; {ecs.workspace.switch2} shows the same in C",
  depends = { sprite = "0.1", sprite_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "sprite.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "sprite_c.panel" } } } } },
  },
}
