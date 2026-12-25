-- An empty panel, for test_call.lua: process runs OpenECS, and fs gives the folder that it is in
---@type ecs.Preset
return {
  format = 5,
  name = "outside_call",
  version = "0.1.0",
  app = { id = "openecs.example.outside_call", name = "Outside" },
  hint = "Nothing is here: a test that calls a tool's functions from the command line uses this preset",
  depends = { process = "0.1", fs = "0.1", panels = "0.1" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
