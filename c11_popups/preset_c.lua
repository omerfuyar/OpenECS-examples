-- Run it with: OpenECS --preset examples/c11_popups/preset_c.lua
-- The picker in C: right-click the panel to choose its colour from a menu, whose row More opens a submenu.
---@type ecs.Preset
return {
  format = 5,
  name = "popups_c",
  version = "0.1.0",
  app = { id = "openecs.example.popups_c", name = "Popups in C" },
  hint = "Right-click the panel to choose its colour from a menu",
  depends = { picker_c = "0.1" },
  pluginsDir = ".",
  -- Ctrl+F opens the finder, as the title bar's field does
  keys = { ["Ctrl+F"] = "picker_c.find" },
  -- the title bar's menus, in order: the plugins add their items to them, and the core its own to File, Panel and Window
  menus = { "File", "Colour", "Panel", "Window" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "picker_c.panel" } } } } },
  },
}
