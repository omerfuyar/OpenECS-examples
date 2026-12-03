-- Run it with: OpenECS --preset examples/c11_popups/preset_c.lua
-- The picker in C: right-click the panel to choose its colour from a menu, whose row More opens a submenu.
---@type ecs.Preset
return {
  format = 3,
  name = "popups_c",
  version = "0.1.0",
  app = { id = "openecs.example.popups_c", name = "Popups in C" },
  hint = "Right-click the panel to choose its colour from a menu",
  depends = { picker_c = "0.1" },
  pluginsDir = ".",
  -- Ctrl+F opens the finder, as the title bar's field does
  keys = { ["Ctrl+F"] = "picker_c.find" },
  settings = {
    -- a button at the right of the title bar, drawn as a field with its keys; a click opens the finder below it
    ["ecs.titleButtons"] = { { "picker_c.find", label = "Find a colour", side = "right", look = "field", width = 200 } },
  },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "picker_c.panel" } } } } },
  },
}
