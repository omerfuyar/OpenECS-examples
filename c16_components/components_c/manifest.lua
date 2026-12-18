---@type ecs.Manifest
return {
  name = "components_c",
  version = "0.1.0",
  api = 10,
  description = "The counters of the components plugin, written in C with ui's macros",
  depends = { ui = "0.1" },
  type = "native",
}
