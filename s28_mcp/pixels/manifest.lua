---@type ecs.Manifest
return {
  name = "pixels",
  version = "0.1.0",
  api = 10,
  description = "A small picture that an agent paints and looks at",
  depends = { draw = "0.1", image = "0.1" },
  type = "lua",
}
