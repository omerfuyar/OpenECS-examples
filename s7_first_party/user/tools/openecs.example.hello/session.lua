-- The last session of the example c1_hello, as OpenECS keeps one in the tool's folder, tools/openecs.example.hello/ in OpenECS's folder. Its
-- preset is in no folder of presets, so the session names it by its path, and the launcher lists the tool through it.
-- The test of the launcher names this folder in place of the user's.
---@type ecs.Session
return {
  format = 5,
  name = "hello",
  version = "0.1.0",
  app = { id = "openecs.example.hello", name = "Hello" },
  depends = { hello = "0.1" },
  -- OpenECS writes an absolute path; one relative to this file works too
  preset = "../../../../c1_hello/preset.lua",
  workspaces = { { name = "Main", windows = { { panels = { { type = "hello.greeting", id = 1 } } } } } },
  currentWorkspace = 1,
}
