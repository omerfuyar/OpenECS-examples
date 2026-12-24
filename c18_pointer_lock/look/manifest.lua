---@type ecs.Manifest
return {
  name = "look",
  version = "0.1.0",
  api = 10,
  description = "A view that the mouse turns while the pointer is locked to it",
  depends = { draw = "0.1" },
  type = "lua",
}
