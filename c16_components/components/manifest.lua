---@type ecs.Manifest
return {
  name = "components",
  version = "0.1.0",
  api = 10,
  description = "A component of ui's elements, shown twice, with its own ids and state",
  depends = { ui = "0.1" },
  type = "lua",
}
