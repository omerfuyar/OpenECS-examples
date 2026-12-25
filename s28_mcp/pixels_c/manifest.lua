---@type ecs.Manifest
return {
  name = "pixels_c",
  version = "0.1.0",
  api = 10,
  description = "A small picture that an agent paints and looks at, written in C",
  depends = { draw = "0.1", image = "0.1" },
  type = "native",
}
