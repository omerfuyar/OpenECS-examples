-- the controls in Lua and in C, each in a narrow panel, side by side; beside them again in panels a little wider, and in Lua in a wide one
---@type ecs.Preset
return {
  format = 5,
  name = "ui-narrow",
  version = "0.1.0",
  app = { id = "openecs.example.ui-narrow", name = "Narrow controls" },
  depends = { button = "0.1", button_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { size = 140, panels = { { type = "button.panel" } } },
          { size = 140, panels = { { type = "button_c.panel" } } },
          { size = 260, panels = { { type = "button.panel" } } },
          { size = 260, panels = { { type = "button_c.panel" } } },
          { panels = { { type = "button.panel" } } },
        },
      },
    },
  },
}
