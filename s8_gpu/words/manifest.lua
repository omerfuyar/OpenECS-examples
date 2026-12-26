---@type ecs.Manifest
return {
  name = "words",
  version = "0.1.0",
  api = 10,
  description = "Two panels with the same styled text, one drawn by gpu and one by draw",
  depends = { draw = "0.1", gpu = "0.1" },
  type = "lua",
}
