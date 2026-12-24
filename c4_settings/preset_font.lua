-- the greeting in a tool whose fonts are gone, as when the user's settings name a font that an update of the system moved
---@type ecs.Preset
return {
  format = 5,
  name = "settings-font",
  version = "0.1.0",
  app = { id = "openecs.example.settings-font", name = "Settings font" },
  depends = { greeter = "0.1" },
  pluginsDir = ".",
  settings = { ["ecs.font"] = "gone.ttf", ["draw.monoFont"] = "gone.ttf" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "greeter.panel" } } } } },
  },
}
