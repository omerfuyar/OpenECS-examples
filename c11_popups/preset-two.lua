-- Two panels of the example side by side, for test-taken.lua.
---@type ecs.Preset
return {
  format = 5,
  name = "popups-two",
  version = "0.1.0",
  app = { id = "openecs.example.popups", name = "Popups" },
  depends = { picker = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { split = "horizontal", { panels = { { type = "picker.panel" } } }, { panels = { { type = "picker.panel" } } } } } },
  },
}
