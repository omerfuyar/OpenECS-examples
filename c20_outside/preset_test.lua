-- For test_types.lua and test_call.lua: functions that take and give every type, and end in every way, in Lua and in C, and who calls them from Lua and
-- from C.
---@type ecs.Preset
return {
  format = 5,
  name = "outside_test",
  version = "0.1.0",
  app = { id = "openecs.example.outside_test", name = "Outside" },
  depends = { echo = "0.1", echo_c = "0.1", remote = "0.1", remote_c = "0.1" },
  pluginsDir = ".",
  open = "echo.open",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "remote.panel" } } } } },
  },
}
