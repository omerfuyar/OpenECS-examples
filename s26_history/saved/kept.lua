-- The session of a tally that the user opened after others, which are closed now, so its number is not the first (test_kept.lua).
---@type ecs.Session
return {
  format = 5,
  name = "history",
  version = "0.1.0",
  app = { id = "openecs.example.history", name = "History" },
  depends = { tally = "0.1", history = "0.1" },
  pluginsDir = "..",
  workspaces = {
    { name = "Main",
      focus = 7,
      windows = {
        { split = "horizontal",
          { share = 2, panels = { { type = "tally.panel", id = 7 } } },
          { share = 1, panels = { { type = "history.list", id = 3 } } },
        },
      },
    },
  },
  currentWorkspace = 1,
}
