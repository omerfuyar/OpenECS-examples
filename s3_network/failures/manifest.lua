---@type ecs.Manifest
return {
  name = "failures",
  version = "0.1.0",
  api = 10,
  description = "Connections that fail, each in its own way, and what net says of them",
  depends = { net = "0.1", draw = "0.1" },
  type = "lua",
}
