-- Run it with: OpenECS --preset examples/c7_events/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "events",
  version = "0.1.0",
  app = { id = "openecs.example.events", name = "Events" },
  hint = "The panels count the ticker's ticks; {panels.open} opens another panel, and every panel hears that it opened",
  depends = { listener = "0.1" }, -- with the plugins that it depends on: ticker and heard_c
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { split = "horizontal", { panels = { { type = "listener.panel" } } }, { panels = { { type = "heard_c.panel" } } } } } },
  },
}
