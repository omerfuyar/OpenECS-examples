-- An empty panel, for the tests that run OpenECS itself, test_failing.lua and test_path.lua, and the tests that they run, failing.lua and
-- path.lua: process runs OpenECS, and fs gives the folder that it is in
---@type ecs.Preset
return {
  format = 5,
  name = "nested",
  version = "0.1.0",
  app = { id = "openecs.example.nested", name = "Nested" },
  hint = "Nothing is here: the tests that run OpenECS itself use this preset",
  depends = { process = "0.1", fs = "0.1", panels = "0.1" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
