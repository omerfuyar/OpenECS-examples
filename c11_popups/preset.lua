-- Run it with: OpenECS --preset examples/c11_popups/preset.lua
-- Right-click the panel to choose its colour from a menu, or find one by its name with the title bar's field or Ctrl+F.
---@type ecs.Preset
return {
  format = 5,
  name = "popups",
  version = "0.1.0",
  app = { id = "openecs.example.popups", name = "Popups" },
  hint = "Right-click the panel to choose its colour from a menu",
  depends = { picker = "0.1" },
  pluginsDir = ".",
  -- Ctrl+F opens the finder, as the title bar's field does
  keys = { ["Ctrl+F"] = "picker.find" },
  -- the title bar's menus, in order: the plugins add their items to them, and the core its own to File, Panel and Window
  menus = { "File", "Colour", "Panel", "Window" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "picker.panel" } } } } },
  },
}
