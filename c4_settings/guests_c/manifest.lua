---@type ecs.Manifest
return {
  name = "guests_c",
  version = "0.1.0",
  api = 10,
  description = "A list of guests whom the greeter greets, in C",
  type = "native",
  depends = { greeter = "0.1" },
}
