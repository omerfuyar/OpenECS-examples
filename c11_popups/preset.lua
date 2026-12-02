-- Run it with: OpenECS --preset examples/c11_popups/preset.lua
-- Right-click the panel to choose its colour from a menu, or find one by its name with the title bar's field or Ctrl+F.
---@type ecs.Preset
return {
  format = 3,
  name = "popups",
  version = "0.1.0",
  app = { id = "openecs.example.popups", name = "Popups" },
  hint = "Right-click the panel to choose its colour from a menu",
  depends = { picker = "0.1" },
  pluginsDir = ".",
  -- Ctrl+F opens the finder, as the title bar's field does
  keys = { ["Ctrl+F"] = "picker.find" },
  settings = {
    -- a button at the right of the title bar, drawn as a field with its keys; a click opens the finder below it
    ["ecs.titleButtons"] = { { "picker.find", label = "Find a colour", side = "right", look = "field", width = 200 } },
  },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "picker.panel" } } } } },
  },
}
