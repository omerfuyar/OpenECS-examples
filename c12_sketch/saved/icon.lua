-- A session of the sketch tool, saved in a folder of its own. Its app's icon is the preset's, a path relative to the preset's folder, not
-- to the session's, so the tool shows the preset's icon when it starts from the session.
---@type ecs.Session
return {
  format = 5,
  name = "sketch",
  version = "0.1.0",
  app = { id = "openecs.sketch", name = "Sketch", icon = "icon.png" },
  depends = { sketch_c = "0.1", sketch_lua = "0.1" },
  pluginsDir = "..",
  -- a name, or a path relative to this file; OpenECS writes an absolute path
  preset = "../preset.lua",
  workspaces = {
    { name = "C", windows = { { panels = { { type = "sketch_c.canvas", id = 1 } } } } },
  },
  currentWorkspace = 1,
}
