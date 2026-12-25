-- The last session of a tool whose preset is gone, so nothing starts it, and the launcher leaves it out.
---@type ecs.Session
return {
  format = 5,
  name = "gone",
  version = "0.1.0",
  app = { id = "openecs.example.gone", name = "Gone" },
  depends = { shapes = "0.1" },
  preset = "../../../../gone/preset.lua",
  workspaces = { { name = "Main", windows = { { panels = { { type = "shapes.square", id = 1 } } } } } },
  currentWorkspace = 1,
}
