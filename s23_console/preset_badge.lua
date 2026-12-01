-- a console behind another tab, and a console that shows errors alone, behind a tab too
---@type ecs.Preset
return {
  format = 3,
  name = "console-badge",
  version = "0.1.0",
  app = { id = "openecs.example.console-badge", name = "Console's badge" },
  depends = { runner = "0.1", console = "0.1" },
  pluginsDir = ".",
  settings = { ["console.show"] = "Info" },
  workspaces = {
    {
      name = "Main",
      windows = {
        {
          split = "vertical",
          { share = 1, panels = { { type = "console.log" }, { type = "runner.panel" } } },
          { share = 1, panels = { { type = "console.log", state = { show = "error" } }, { type = "runner.panel" } } },
        },
      },
    },
  },
}
