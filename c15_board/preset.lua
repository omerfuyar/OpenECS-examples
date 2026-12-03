-- Run it with: OpenECS --preset examples/c15_board/preset.lua
---@type ecs.Preset
return {
  format = 1,
  name = "board",
  version = "0.1.0",
  app = { id = "openecs.example.board", name = "Board" },
  hint = "Drag blocks and wires; the wheel zooms, and the middle button or Alt with a drag moves the view; a right click beside the blocks adds one; Alt+W, then 2 the same board in C",
  depends = { board = "0.1", board_c = "0.1" },
  pluginsDir = ".",
  workspaces = {
    { name = "Main", windows = { { panels = { { type = "board.panel" } } } } },
    { name = "C",    windows = { { panels = { { type = "board_c.panel" } } } } },
  },
}
