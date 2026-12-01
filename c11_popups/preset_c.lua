-- Run it with: OpenECS --preset examples/c11_popups/preset_c.lua
-- The picker in C: right-click the panel to choose its colour from a menu, whose row More opens a submenu.
---@type ecs.Preset
return {
  format = 1,
  name = "popups_c",
  version = "0.1.0",
  app = { id = "openecs.example.popups_c", name = "Popups in C" },
  hint = "Right-click the panel to choose its colour from a menu",
  depends = { picker_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "picker_c.panel" } } } } },
  },
}
