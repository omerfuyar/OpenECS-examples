-- The same tool with its plugin in C: OpenECS --preset examples/s28_mcp/preset_c.lua --call mcp.serve
---@type ecs.Preset
return {
  format = 5,
  name = "mcp_c",
  version = "0.1.0",
  app = { id = "openecs.example.mcp_c", name = "Pixels" },
  hint = "Nothing is here: an AI agent uses this tool, which it starts with --preset examples/s28_mcp/preset_c.lua --call mcp.serve",
  depends = { pixels_c = "0.1", mcp = "0.1", panels = "0.1" },
  pluginsDir = ".",
  settings = {
    -- what the agent gets before it calls a function, and the files that it can read; their paths start at the program's folder
    ["mcp.instructions"] = "examples/s28_mcp/instructions.md",
    ["mcp.resources"] = { "examples/s28_mcp/palette.csv", "examples/s28_mcp/a picture.png" },
  },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "panels.spacer" } } } } },
  },
}
