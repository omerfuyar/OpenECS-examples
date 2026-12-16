-- Run it with: OpenECS --fresh --preset examples/s27_git/preset.lua
---@type ecs.Preset
return {
  format = 3,
  name = "git",
  version = "0.1.0",
  app = { id = "openecs.example.git", name = "Git" },
  hint = "The test names a folder: the Git panel shows its changes, commits them, pulls, pushes and switches branches, and the files panel marks them",
  depends = { editor_c = "0.1", git = "0.1", files = "0.1" },
  pluginsDir = ".",
  workspaces = {
    {
      name = "Main",
      windows = {
        {
          split = "horizontal",
          { share = 1, panels = { { type = "files.tree" } } },
          { share = 1, panels = { { type = "git.view" } } },
        },
      },
    },
  },
}
