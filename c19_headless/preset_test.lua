-- An empty panel, for test_headless.lua: process runs OpenECS, and fs gives the folder that it is in
---@type ecs.Preset
return {
  format = 5,
  name = "headless",
  version = "0.1.0",
  app = { id = "openecs.example.headless", name = "Headless" },
  hint = "Nothing is here: a test that runs OpenECS without windows uses this preset",
  depends = { process = "0.1", fs = "0.1", panels = "0.1" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
