-- The to-do list in C. Run it with: OpenECS --preset examples/c20_outside/preset_c.lua
---@type ecs.Preset
return {
  format = 5,
  name = "outside_c",
  version = "0.1.0",
  app = { id = "openecs.example.outside_c", name = "Outside in C" },
  hint = "On the right are the functions that the to-do list offers outside the tool; fill in what one takes, and call it",
  depends = { tasks_c = "0.1", remote_c = "0.1", remote = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "tasks_c.panel" } } },
          { panels = { { type = "remote.panel" } } },
        },
      },
    },
  },
}
