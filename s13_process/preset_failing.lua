-- An empty panel, for test_failing.lua and the test that it runs, failing.lua: process runs OpenECS, and fs gives the folder that it is in
---@type ecs.Preset
return {
  format = 5,
  name = "failing",
  version = "0.1.0",
  app = { id = "openecs.example.failing", name = "Failing" },
  hint = "Nothing is here: a test of a test that fails uses this preset",
  depends = { process = "0.1", fs = "0.1", panels = "0.1" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
