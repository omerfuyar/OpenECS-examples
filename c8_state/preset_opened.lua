-- The tools that were opened, in Lua at the left and in C at the right.
-- Run it with: OpenECS --preset examples/c8_state/preset_opened.lua
---@type ecs.Preset
return {
  format = 5,
  name = "opened",
  version = "0.1.0",
  app = { id = "openecs.example.opened", name = "Opened" },
  hint = "The tools that you opened, the last one first: Open starts one, and × forgets that it was opened",
  depends = { opened = "0.1", opened_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "opened.panel" } } },
          { panels = { { type = "opened_c.panel" } } },
        },
      },
    },
  },
}
