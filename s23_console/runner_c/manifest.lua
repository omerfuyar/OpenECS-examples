---@type ecs.Manifest
return {
  name = "runner_c",
  version = "0.1.0",
  api = 10,
  description = "Adds an entry with links to the console from C",
  depends = { console = "0.1" },
  type = "native",
}
