-- Run it with: OpenECS --preset examples/c4_settings/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "settings",
  version = "0.1.0",
  app = { id = "openecs.example.settings", name = "Settings" },
  hint = "{settings.open} opens the settings: change the greeting's name, colour and size, and the panel follows. {guests_c.greetNext} greets the next guest, and {guests_c.keep} keeps them",
  depends = { greeter = "0.1", guests_c = "0.1" },
  pluginsDir = ".",
  keys = { N = "guests_c.greetNext", ["Shift+N"] = "guests_c.keep" },
  settings = { ["greeter.name"] = "OpenECS" }, -- a preset sets values over the plugin's defaults; the user's settings win over both
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "greeter.panel" } } } } },
  },
}
