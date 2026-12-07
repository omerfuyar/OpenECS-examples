-- The viewer of preset.lua with the setting ui.gpu off, so ui draws its panel into pixels
-- Run it with: OpenECS --fresh --preset examples/s22_viewer/preset_pixels.lua
---@type ecs.Preset
return {
  format = 5,
  name = "viewer-pixels",
  version = "0.1.0",
  app = { id = "openecs.example.viewer", name = "Viewer" },
  hint = "The buttons in the title bar show an image, a sound, then this example's own code",
  depends = { gallery = "0.1", viewer = "0.1" },
  pluginsDir = ".",
  settings = {
    ["ui.gpu"] = false,
  },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "viewer.file" } } } } },
  },
}
