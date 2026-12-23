-- the greeting with a colour that is not one of greeter.color's choices, as a session saved before a choice was renamed holds, and a size
-- above greeter.size's max; and a plugin whose settings the core does not declare
---@type ecs.Preset
return {
  format = 1,
  name = "settings-ignored",
  version = "0.1.0",
  app = { id = "openecs.example.settings-ignored", name = "Settings ignored" },
  depends = { greeter = "0.1", mistaken = "0.1" },
  pluginsDir = ".",
  settings = { ["greeter.name"] = "OpenECS", ["greeter.color"] = "purple", ["greeter.size"] = 200 },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "greeter.panel" } } } } },
  },
}
