-- the controls in Lua and in C, side by side, in a tool that gives Escape something to do
---@type ecs.Preset
return {
  format = 5,
  name = "ui-keys",
  version = "0.1.0",
  app = { id = "openecs.example.ui-keys", name = "Controls and keys" },
  depends = { button = "0.1", button_c = "0.1" },
  pluginsDir = ".",
  settings = { ["ecs.windowHeight"] = 1000 },
  keys = { Escape = "ecs.layout.maximize" },
  workspaces = {
    { name = "Main", windows = { { split = "horizontal", { panels = { { type = "button.panel" } } }, { panels = { { type = "button_c.panel" } } } } } },
  },
}
