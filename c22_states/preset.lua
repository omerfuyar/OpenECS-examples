-- Run it with: OpenECS --preset examples/c22_states/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "states",
  version = "0.1.0",
  app = { id = "openecs.example.states", name = "States" },
  hint = "Drag from a box's edge to another box for an arrow, or beside the boxes for a new box; a click chooses a box or an arrow, and Delete takes it away; {ecs.workspace.switch2} shows the same in C",
  depends = { states = "0.1", states_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "states.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "states_c.panel" } } } } },
  },
}
