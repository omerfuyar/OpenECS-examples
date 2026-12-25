---@type ecs.Manifest
return {
  name = "tasks_c",
  version = "0.1.0",
  api = 10,
  description = "A to-do list whose functions a script or another program uses, written in C",
  depends = { ui = "0.1" },
  type = "native",
}
