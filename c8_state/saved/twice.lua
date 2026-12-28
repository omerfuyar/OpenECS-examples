-- A session whose two panels have the same number, which OpenECS never writes.
---@type ecs.Session
return {
  format = 5,
  name = "state",
  version = "0.0.1",
  app = { id = "openecs.example.state", name = "State" },
  depends = { marks = "0.1" },
  pluginsDir = "..",
  workspaces = {
    { name = "Main",
      focus = 4,
      windows = {
        { shown = 1,
          panels = { { type = "marks.panel", id = 4, stateVersion = 1, state = { dots = { 10, 10 } } },
                     { type = "marks.panel", id = 4, stateVersion = 1, state = { dots = { 20, 20 } } } } },
      },
    },
  },
  currentWorkspace = 1,
}
