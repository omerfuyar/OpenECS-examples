---@type ecs.Manifest
return {
  name = "button_c",
  version = "0.1.0",
  api = 10,
  description = "The controls of the button plugin, written in C with ui's macros",
  depends = { draw = "0.1", ui = "0.1" },
  type = "native",
}
