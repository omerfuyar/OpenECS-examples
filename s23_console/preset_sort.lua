-- the runner and a console without the setting console.sort, which shows the newest entries first
---@type ecs.Preset
return {
  format = 3,
  name = "console-sort",
  version = "0.1.0",
  app = { id = "openecs.example.console-sort", name = "Console's order" },
  hint = "Run adds a program's output to the console; a click on the place that an entry names, or a double click on the entry, opens the file in the code editor",
  depends = { runner = "0.1", console = "0.1" },
  pluginsDir = ".",
  -- the command that opens a file at a line; here it only marks the file, so the test sees that a click ran it
  -- and a new console shows Info, and the levels above it, as the program's prints are info
  settings = { ["console.editor"] = "touch {file}.{line}", ["console.show"] = "Info" },
  workspaces = {
    {
      name = "Main",
      windows = {
        {
          split = "vertical",
          { size = 48, panels = { { type = "runner.panel" } } },
          { share = 1, panels = { { type = "console.log" } } },
        },
      },
    },
  },
}
