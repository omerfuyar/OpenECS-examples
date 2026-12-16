-- A session of the counters, as quitting saves it: ui's part of each panel's state holds the first counter's state, which persists, beside the
-- panel's own, and the Lua panel's first section closed.
---@type ecs.Session
return {
  format = 5,
  name = "components",
  version = "0.1.0",
  app = { id = "openecs.example.components", name = "Components" },
  depends = { components = "0.1", components_c = "0.1" },
  pluginsDir = "..",
  preset = "../preset.lua",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "components.panel", id = 1,
      state = { ui = { folds = { ["first.card"] = false }, states = { ["first.count"] = { value = 5 } } }, own = {} } } } } } },
    -- a C state is its bytes: an i32 of 7
    { name = "C", windows = { { panels = { { type = "components_c.panel", id = 2, state = { ui = { states = { ["first.count"] = "\7\0\0\0" } } } } } } } },
  },
  currentWorkspace = 1,
}
