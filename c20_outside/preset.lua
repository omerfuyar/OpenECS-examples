-- Run it with: OpenECS --preset examples/c20_outside/preset.lua
-- A script calls the functions that it offers with --call, which opens no window: OpenECS --preset examples/c20_outside/preset.lua --call tasks.add "Buy milk"
-- and --services in its place lists them.
---@type ecs.Preset
return {
  format = 5,
  name = "outside",
  version = "0.1.0",
  app = { id = "openecs.example.outside", name = "Outside" },
  hint = "On the right are the functions that the to-do list offers outside the tool; fill in what one takes, and call it",
  depends = { tasks = "0.1", remote = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "tasks.panel" } } },
          { panels = { { type = "remote.panel" } } },
        },
      },
    },
  },
}
