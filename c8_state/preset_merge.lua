-- The preset of test_merge.lua, as a newer version of a tool gives it: beside the marks, it added the launcher to the first group, the panel list
-- in a group of its own, and the workspace Extra, since saved/merged.lua was saved; the plugin list it had then too.
---@type ecs.Preset
return {
  format = 1,
  name = "merge",
  version = "0.2.0",
  app = { id = "openecs.example.merge", name = "Merge" },
  depends = { marks = "0.1", launcher = "0.1", panels = "0.1", plugins = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { panels = { { type = "marks.panel" }, { type = "launcher.list" } } },
          { panels = { { type = "marks.panel" } } },
          { panels = { { type = "plugins.list" } } },
          { panels = { { type = "panels.list" } } },
        },
      },
    },
    { name = "Extra", windows = { { panels = { { type = "marks.panel" } } } } },
  },
}
