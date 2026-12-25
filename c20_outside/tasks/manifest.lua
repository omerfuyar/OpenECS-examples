---@type ecs.Manifest
return {
  name = "tasks",
  version = "0.1.0",
  api = 10,
  description = "A to-do list whose functions a script or another program uses",
  depends = { ui = "0.1" },
  type = "lua",
}
