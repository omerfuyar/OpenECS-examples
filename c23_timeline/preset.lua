-- Run it with: OpenECS --preset examples/c23_timeline/preset.lua
---@type ecs.Preset
return {
  format = 5,
  name = "timeline",
  version = "0.1.0",
  app = { id = "openecs.example.timeline", name = "Song" },
  hint = "Click the ruler or the song to go there, and drag the flags of its parts; the wheel moves along it, Ctrl and the wheel zoom, and F shows it whole; {ecs.workspace.switch2} shows the same in C",
  depends = { song = "0.1", song_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "song.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "song_c.panel" } } } } },
  },
}
