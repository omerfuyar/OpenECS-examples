---@type ecs.Manifest
return {
  name = "sprite",
  version = "0.1.0",
  api = 10,
  description = "A picture of a few pixels that is painted one by one, on ui's canvas, which moves and zooms it",
  depends = { draw = "0.1", gpu = "0.1", ui = "0.1" },
  type = "lua",
}
