---@type ecs.Manifest
return {
  name = "board",
  version = "0.1.0",
  api = 10,
  description = "A board of blocks and wires, built with ui's board",
  depends = { draw = "0.1", ui = "0.1" },
  type = "lua",
}
