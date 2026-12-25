-- lists with columns, in Lua and in C, side by side
---@type ecs.Preset
return {
  format = 5,
  name = "ui-tiles",
  version = "0.1.0",
  app = { id = "openecs.example.ui-tiles", name = "Tiles" },
  hint = "The arrows choose a colour, and a double click in the palette puts one on the shelf",
  depends = { tiles = "0.1", tiles_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { split = "horizontal", { panels = { { type = "tiles.panel" } } }, { panels = { { type = "tiles_c.panel" } } } } } },
  },
}
