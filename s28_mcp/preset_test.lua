-- An empty panel, for the tests: process runs OpenECS as an agent does, and parse reads its answers
---@type ecs.Preset
return {
  format = 5,
  name = "mcp_test",
  version = "0.1.0",
  app = { id = "openecs.example.mcp_test", name = "MCP test" },
  hint = "Nothing is here: the tests that serve the other presets use this one",
  depends = { process = "0.1", fs = "0.1", parse = "0.1", panels = "0.1" },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
