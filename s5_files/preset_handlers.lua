-- Run it with: OpenECS --fresh --preset examples/s5_files/preset_handlers.lua
---@type ecs.Preset
return {
  format = 3,
  name = "shelf",
  version = "0.1.0",
  app = { id = "openecs.example.shelf", name = "Shelf" },
  hint = "The panel shows the folder that shelf.start gives, and the shelf says what it does with the files",
  depends = { files = "0.1", shelf = "0.1", shelf_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "files.tree" } } } } },
  },
}
