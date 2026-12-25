-- The board of preset.lua with the setting ui.gpu off: ui.panelType and Ui_PanelType put both panels on pixels, and draw draws them
-- Run it with: OpenECS --preset examples/c15_board/preset_pixels.lua
---@type ecs.Preset
return {
  format = 5,
  name = "board-pixels",
  version = "0.1.0",
  app = { id = "openecs.example.board", name = "Board" },
  hint = "The same board as preset.lua, drawn into pixels, as the setting ui.gpu is off; {ecs.workspace.switch2} shows it in C",
  depends = { board = "0.1", board_c = "0.1" },
  pluginsDir = ".",
  settings = { ["ui.gpu"] = false },
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "board.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "board_c.panel" } } } } },
  },
}
