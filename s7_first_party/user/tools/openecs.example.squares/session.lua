-- The last session of the tool squares, whose preset is in the user's presets folder, so the launcher lists it already: a path that leads there
-- adds no second entry.
---@type ecs.Session
return {
  format = 5,
  name = "squares",
  version = "0.1.0",
  app = { id = "openecs.example.squares", name = "Squares" },
  depends = { shapes = "0.1" },
  preset = "../../presets/squares.lua",
  workspaces = { { name = "Main", windows = { { panels = { { type = "shapes.square", id = 1 } } } } } },
  currentWorkspace = 1,
}
