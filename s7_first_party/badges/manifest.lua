---@type ecs.Manifest
return {
  name = "badges",
  version = "0.1.0",
  api = 10,
  description = "A badge that shows a word in the shapes' color; it needs shapes, so shapes stays enabled while it is",
  depends = { shapes = "0.1", draw = "0.1" },
  type = "lua",
}
