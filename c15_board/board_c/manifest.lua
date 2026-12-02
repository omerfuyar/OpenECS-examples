---@type ecs.Manifest
return {
  name = "board_c",
  version = "0.1.0",
  api = 4,
  description = "The board of the board plugin, written in C with ui's macros",
  depends = { ui = "0.1" },
  type = "native",
}
