-- Run it with: OpenECS --preset examples/c5_services/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "services",
  version = "0.1.0",
  app = { id = "openecs.example.services", name = "Services" },
  hint = "Click a panel to count: every panel adds to the same counter. Alt+W, then ., opens another panel",
  depends = { tally = "0.1", bonus = "0.1", switch = "0.1" }, -- tally depends on counter, so counter loads too; bonus calls tally from C
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "tally.panel" } } },
          { panels = { { type = "tally.panel" } } },
        },
      },
    },
  },
}
