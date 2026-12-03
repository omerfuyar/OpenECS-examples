-- The same session, but its preset is gone, so it opens as it was saved: with the menus, keys and settings that it kept.
---@type ecs.Session
return {
  format = 4,
  name = "state",
  version = "0.0.1",
  app = { id = "openecs.example.state", name = "State" },
  depends = { marks = "0.1" },
  pluginsDir = "..",
  settings = { ["ecs.titleMenus"] = { { label = "Old", "ecs.app.quit" } }, ["ecs.reloadPlugins"] = false },
  keys = { ["Ctrl+P"] = "ecs.layout.popOut" },
  -- a name, or a path relative to this file; OpenECS writes an absolute path
  preset = "../missing.lua",
  workspaces = {
    { name = "Main",
      keys = { ["Ctrl+M"] = "ecs.layout.maximize" },
      focus = 2,
      windows = {
        { split = "vertical",
          { locked = true, panels = { { type = "marks.panel", id = 1, stateVersion = 1, state = { dots = { 10, 10 } } } } },
          { panels = { { type = "marks.panel", id = 2, stateVersion = 1, state = { dots = { 20, 20, 30, 30 } } },
                       { type = "marks.panel", id = 3, stateVersion = 1, state = { dots = {} } } } },
        },
      },
    },
  },
  currentWorkspace = 1,
  pluginState = { marks = { state = { placed = 7 }, stateVersion = 1 } },
}
