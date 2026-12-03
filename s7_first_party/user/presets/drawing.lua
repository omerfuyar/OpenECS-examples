-- A second preset in the user's presets folder, presets/ in OpenECS's folder: the launcher lists the presets by their tools' names.
-- The test of the launcher names this folder in place of the user's.
---@type ecs.Preset
return {
  format = 1,
  name = "drawing",
  version = "0.1.0",
  app = { id = "openecs.example.drawing", name = "Drawing" },
  depends = { shapes = "0.1" },
  pluginsDir = "../..",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "shapes.square" } } } } },
  },
}
