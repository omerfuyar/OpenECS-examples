---@type ecs.Manifest
return {
  name = "greeter",
  version = "0.1.0",
  api = 10,
  description = "A greeting whose words, colour and size are settings",
  depends = { draw = "0.1" },
  type = "lua",
}
