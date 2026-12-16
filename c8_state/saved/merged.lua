-- A session that an older version of the tool saved, when its preset had two marks and the plugin list in Main; the user closed the plugin list and
-- resized the groups. presetPanels counts the preset's panels then, so the next start adds only what the preset added since.
---@type ecs.Session
return {
  format = 4,
  name = "merge",
  version = "0.1.0",
  app = { id = "openecs.example.merge", name = "Merge" },
  depends = { marks = "0.1" },
  pluginsDir = "..",
  preset = "../preset_merge.lua",
  presetPanels = { Main = { ["marks.panel"] = 2, ["plugins.list"] = 1 } },
  workspaces = {
    { name = "Main",
      windows = {
        { split = "horizontal",
          { share = 3, locked = true, panels = { { type = "marks.panel", id = 1, stateVersion = 1, state = { dots = { 10, 10 } } } } },
          { share = 1, panels = { { type = "marks.panel", id = 2, stateVersion = 1, state = { dots = {} } } } },
        },
      },
    },
  },
  currentWorkspace = 1,
}
