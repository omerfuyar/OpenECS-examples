-- Run it with: OpenECS --fresh --preset examples/c18_pointer_lock/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "pointer lock",
  version = "0.1.0",
  app = { id = "openecs.example.pointerLock", name = "Look around" },
  hint = "Press on a view to look around with the mouse; Escape gives the pointer back",
  depends = { look = "0.1", look_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { split = "vertical",
            { panels = { { type = "look.view" } } },
            { panels = { { type = "look.view" } } },
          },
          { panels = { { type = "look_c.view" } } },
        },
      },
    },
  },
}
