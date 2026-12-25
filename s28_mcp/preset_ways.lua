-- Every type and end of a call, for test_ways.lua
---@type ecs.Preset
return {
  format = 5,
  name = "mcp_ways",
  version = "0.1.0",
  app = { id = "openecs.example.mcp_ways", name = "Ways" },
  hint = "Nothing is here: test_ways.lua serves this tool",
  depends = { ways = "0.1", mcp = "0.1", panels = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
